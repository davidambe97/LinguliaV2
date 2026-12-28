const {onRequest, onCall, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const admin = require("firebase-admin");
const crypto = require("crypto");
const {aiCredits} = require("./ai_credits");
const {
  averageMastery,
  expansionPlan,
  buildVocabularyFirstExercise,
  validateVocabularyFirstExercise,
  llmUserPayload,
  LLM_SYSTEM_PROMPT,
  MULTILINGUAL_PROMPT,
  practiceLanguageCode,
  storedPracticeLanguage,
  practiceCollectionCode,
  loadCollectionVocabulary,
  practiceGloss,
  cacheKeyFor,
  mintIntroducedId,
  isDuplicateCandidate,
} = require("./practice_engine");

admin.initializeApp();

const aiApiKey = defineSecret("AI_API_KEY");

/**
 * @param {object|undefined} entitlement RevenueCat entitlement.
 * @return {boolean} Whether the entitlement is currently active.
 */
function entitlementActive(entitlement) {
  if (!entitlement) return false;
  if (!entitlement.expires_date) return true;
  return Date.parse(entitlement.expires_date) > Date.now();
}

/** Max generatePractice calls per user per rolling hour. */
const RATE_LIMIT_PER_HOUR = 20;
/** Cache TTL for identical vocab selections (ms). */
const CACHE_TTL_MS = 6 * 60 * 60 * 1000;
/** Reject raw vocabularyIds arrays larger than this before work. */
const MAX_RAW_VOCAB_IDS = 32;

/**
 * Legacy notification HTTP function (unchanged behaviour).
 */
exports.sendUserNotification = onRequest(async (req, res) => {
  const userId = req.body.userId;

  if (!userId) {
    res.status(400).send("User ID is required.");
    return;
  }

  // Fetch user's notification settings from Firestore
  const userSettingsSnapshot = await admin.firestore()
      .collection("users")
      .doc(userId)
      .collection("notificationSettings")
      .doc("settings")
      .get();

  if (!userSettingsSnapshot.exists) {
    res.status(404).send("User settings not found.");
    return;
  }

  const settings = userSettingsSnapshot.data();
  const notificationsEnabled =
   settings && settings.notificationsEnabled || false;
  const frequency = settings && settings.frequency ? settings.frequency : 1; //

  if (notificationsEnabled) {
    const payload = {
      notification: {
        title: "Scheduled Notification",
        body: "This is your custom notification!",
      },
    };

    // Use frequency to set the delay for notification
    const notificationDelay = frequency * 60 * 1000; // Convert frequency

    setTimeout(async () => {
      try {
        await admin.messaging().sendToDevice(userId, payload);
        console.log("Notification sent!");
      } catch (error) {
        console.error("Error sending notification:", error);
      }
    }, notificationDelay);

    res.status(200).send(`Notification scheduled in ${frequency} minutes.`);
  } else {
    res.status(200).send("Notifications are disabled for this user.");
  }
});

// Available without AI_API_KEY or a connected payment provider.
exports.getBillingStatus = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to view billing.");
  }
  return aiCredits(admin.firestore(), request.auth.uid).status();
});

// Syncs RevenueCat entitlements onto the signed-in Firebase user.
// REVENUECAT_SECRET_KEY stays in Secret Manager and is never sent to Flutter.
exports.syncStorePurchases = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to sync purchases.");
  }
  const credits = aiCredits(admin.firestore(), request.auth.uid);
  const secret = (process.env.REVENUECAT_SECRET_KEY || "").trim();
  if (!secret) {
    return credits.status();
  }
  const response = await fetch(
      "https://api.revenuecat.com/v1/subscribers/" +
      encodeURIComponent(request.auth.uid),
      {headers: {Authorization: `Bearer ${secret}`}},
  );
  if (!response.ok) {
    throw new HttpsError(
        "unavailable",
        "Could not verify store purchases.",
    );
  }
  const body = await response.json();
  const subscriber = body.subscriber || {};
  const entitlements = subscriber.entitlements || {};
  const plus = entitlementActive(entitlements.plus);
  const adFree = entitlementActive(entitlements.ad_free);
  const creditGrants = [];
  const packs = (subscriber.non_subscriptions || {})
      .lingulia_ai_credits_50 || [];
  for (const pack of packs) {
    const id = pack.id || pack.store_transaction_id;
    if (id) creditGrants.push({id: String(id), credits: 50});
  }
  return credits.applyStoreState({plus, adFree, creditGrants});
});

/**
 * AI Practice Engine — callable `generatePractice`.
 *
 * Auth required. Validates vocabulary ownership. Never writes vocabulary
 * translations. Uses the server-side AI_API_KEY secret.
 */
const practiceOptions = {
  secrets: [aiApiKey],
  timeoutSeconds: 60,
  memory: "256MiB",
};
exports.generatePractice = onCall(practiceOptions, (request) =>
  generatePractice(request, false));
exports.generateMultilingualPractice = onCall(practiceOptions, (request) =>
  generatePractice(request, true));
exports.generateCollectionPractice = onCall(practiceOptions, (request) =>
  generatePractice(request, true, true));

/**
 * @param {object} request
 * @param {boolean} multilingual
 * @param {boolean} collectionScoped
 * @return {Promise<object>}
 */
async function generatePractice(
    request, multilingual, collectionScoped = false,
) {
  if (!request.auth || !request.auth.uid) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }

  const uid = request.auth.uid;
  const data = request.data || {};
  const languages = multilingual ? {
    mainLanguage: practiceLanguageCode(data.mainLanguage),
    practiceLanguage: practiceLanguageCode(data.practiceLanguage),
  } : null;
  if (languages && (!languages.mainLanguage || !languages.practiceLanguage)) {
    throw new HttpsError(
        "invalid-argument", "Choose a main language and a practice language.",
    );
  }
  const collection = collectionScoped ?
    practiceCollectionCode(data.collection) : null;
  if (collectionScoped && !collection) {
    throw new HttpsError("invalid-argument", "Choose a practice collection.");
  }

  if (Array.isArray(data.vocabularyIds) &&
      data.vocabularyIds.length > MAX_RAW_VOCAB_IDS) {
    throw new HttpsError(
        "invalid-argument",
        `vocabularyIds must have at most ${MAX_RAW_VOCAB_IDS} raw entries.`,
    );
  }

  const vocabularyIds = normalizeIdList(data.vocabularyIds);
  const generalIds = collection ? data.generalVocabularyIds || [] : [];
  if (!Array.isArray(generalIds) || generalIds.length > MAX_RAW_VOCAB_IDS) {
    throw new HttpsError("invalid-argument", "Invalid General vocabulary.");
  }
  const fromGeneral = new Set(normalizeIdList(generalIds));
  if ([...fromGeneral].some((id) => !vocabularyIds.includes(id))) {
    throw new HttpsError("invalid-argument", "Invalid General vocabulary.");
  }
  const promptHint = typeof data.promptHint === "string" ?
    data.promptHint.trim().slice(0, 240) :
    "";
  const forceRefresh = data.forceRefresh === true;
  const expansionRequested = data.expansionEnabled !== false;
  const apiKey = (aiApiKey.value() || "").trim();
  if (!apiKey) {
    throw new HttpsError(
        "failed-precondition",
        "Live AI practice needs the Firebase Functions secret AI_API_KEY.",
    );
  }

  if (vocabularyIds.length === 0) {
    throw new HttpsError(
        "invalid-argument",
        "Select at least one vocabulary item.",
    );
  }
  if (vocabularyIds.length > 8) {
    throw new HttpsError(
        "invalid-argument",
        "Select at most 8 vocabulary items.",
    );
  }

  // Throttle before expensive work.
  await enforceRateLimit(uid);
  let owned = collection ?
    await loadCollectionVocabulary(
        admin.firestore().collection("users").doc(uid),
        vocabularyIds, collection, fromGeneral,
    ) :
    await loadOwnedVocabulary(uid, vocabularyIds);
  if (owned.length !== vocabularyIds.length) {
    throw new HttpsError(
        "permission-denied",
        "One or more vocabulary items are not owned by this user.",
    );
  }
  if (languages) {
    const {mainLanguage, practiceLanguage} = languages;
    const wrongLanguage = (item) =>
      collection ?
        item.assignedLanguageCode &&
          item.assignedLanguageCode !== practiceLanguage :
        item.recordedLanguageCode !== practiceLanguage;
    if (owned.some(wrongLanguage)) {
      throw new HttpsError(
          "invalid-argument",
          "Choose words that match the practice language.",
      );
    }
    owned = owned.map((item) => ({
      ...item,
      languageCode: practiceLanguage,
      recordedLanguageCode: practiceLanguage,
      gloss: practiceGloss(item, mainLanguage),
    }));
  }

  const credits = aiCredits(admin.firestore(), uid);
  const billing = await credits.status();
  const plus = billing.plus === true;
  const masteryRows = await loadMasteryRows(uid, owned.map((item) => item.id));
  const practiced = masteryRows.some((row) => (row.repetitions || 0) > 0);
  const plan = expansionPlan({
    plus,
    expansionEnabled: plus && expansionRequested,
    selectedCount: owned.length,
    averageMastery: averageMastery(masteryRows),
    practiced,
  });
  let dictionary = !languages || plan.newCount > 0 ?
    await loadAllOwnedVocabulary(uid) : owned;
  let introduced = plan.expansionEnabled ?
    await loadIntroducedVocabulary(uid) :
    [];
  if (languages) {
    const inPracticeLanguage = (item) =>
      item.recordedLanguageCode === languages.practiceLanguage;
    dictionary = dictionary.filter(inPracticeLanguage).map((item) => ({
      ...item,
      gloss: practiceGloss(item, languages.mainLanguage),
    }));
    introduced = introduced.filter((item) =>
      practiceLanguageCode(item.languageCode) === languages.practiceLanguage);
  }

  // Never mutate vocabulary docs — read-only ownership check above.
  const providerMode = apiKey.startsWith("sk-ant") ? "anthropic" : "openai";
  const cacheKey = cacheKeyFor(
      owned, promptHint, providerMode, plan.expansionEnabled, plus, languages,
  );

  const cached = !forceRefresh && await readCache(uid, cacheKey);
  if (cached) {
    const attempt = withFreshSessionId(cached);
    await writePracticeSession(uid, attempt);
    return {...attempt, cached: true};
  }
  const reservation = await credits.reserve();
  try {
    const exercise = await generateVocabularyFirstExercise({
      apiKey,
      owned,
      promptHint,
      plan,
      dictionary,
      introduced,
      plus,
      languages,
    });

    const attempt = withFreshSessionId(exercise);
    await writePracticeSession(uid, attempt);
    if (plan.expansionEnabled && Array.isArray(attempt.introduced)) {
      await writeIntroducedVocabulary(uid, attempt.introduced);
    }
    await credits.settle(reservation, true);
    try {
      await writeCache(uid, cacheKey, stripSessionForCache(attempt));
    } catch (error) {
      // The user already has a usable exercise; cache upkeep is optional.
      console.error("Could not cache AI practice:", error.message);
    }
    return {...attempt, cached: false};
  } catch (err) {
    try {
      await credits.settle(reservation, false);
    } catch (error) {
      // An interrupted refund also becomes available when the hold expires.
      console.error("Could not release AI credit:", error.message);
    }
    throw err;
  }
}

/**
 * @param {unknown} value
 * @return {string[]}
 */
function normalizeIdList(value) {
  if (!Array.isArray(value)) return [];
  const seen = new Set();
  const out = [];
  for (const raw of value) {
    if (typeof raw !== "string") continue;
    const id = raw.trim();
    if (!id || id.includes("/") || id.length > 256 || seen.has(id)) continue;
    seen.add(id);
    out.push(id);
  }
  return out;
}

/**
 * Rate limit counter lives under users/{uid}/_server (client writes denied).
 * @param {string} uid
 */
async function enforceRateLimit(uid) {
  const ref = admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("_server")
      .doc("ai_practice_rate");
  const now = Date.now();
  const windowMs = 60 * 60 * 1000;

  await admin.firestore().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.exists ? snap.data() : {};
    const stamps = Array.isArray(data.timestamps) ?
      data.timestamps
          .map((t) => Number(t))
          .filter((t) => Number.isFinite(t) && now - t < windowMs) :
      [];
    if (stamps.length >= RATE_LIMIT_PER_HOUR) {
      throw new HttpsError(
          "resource-exhausted",
          `Rate limit: max ${RATE_LIMIT_PER_HOUR} ` +
          "AI practice generations per hour.",
      );
    }
    stamps.push(now);
    tx.set(ref, {
      timestamps: stamps,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, {merge: true});
  });
}

/**
 * Prefer legacy phrase SoT during dual-read migration; proposed is fallback.
 * @param {string} uid
 * @param {string[]} vocabularyIds
 * @return {Promise<object[]>}
 */
async function loadOwnedVocabulary(uid, vocabularyIds) {
  const db = admin.firestore();
  const userRef = db.collection("users").doc(uid);
  const owned = [];
  let languageCols = null;

  for (const id of vocabularyIds) {
    // Legacy General phrases first (migration SoT).
    const legacy = await userRef.collection("phrases").doc(id).get();
    if (legacy.exists) {
      const d = legacy.data() || {};
      const surface = String(d.phrase || "").trim();
      if (surface && d.archived !== true) {
        owned.push({
          id,
          surfaceForm: surface,
          gloss: d.translation != null ? String(d.translation) : null,
          languageCode: String(d.language || "General"),
          ...readPracticeMetadata(d, "General"),
        });
        continue;
      }
    }

    // Language-specific *phrases
    if (!languageCols) {
      languageCols = (await userRef.listCollections())
          .filter((col) => col.id.endsWith("phrases") && col.id !== "phrases");
    }
    let found = null;
    for (const col of languageCols) {
      const doc = await col.doc(id).get();
      if (!doc.exists) continue;
      const d = doc.data() || {};
      const code = col.id.replace(/phrases$/, "") || "General";
      const surface = String(d.phrase || "").trim();
      if (!surface || d.archived === true) continue;
      found = {
        id,
        surfaceForm: surface,
        gloss: d.translation != null ? String(d.translation) : null,
        languageCode: String(d.language || code),
        ...readPracticeMetadata(d, code),
      };
      break;
    }
    if (found) {
      owned.push(found);
      continue;
    }

    // Proposed vocabulary only if no legacy doc exists.
    const proposed = await userRef.collection("vocabulary").doc(id).get();
    if (proposed.exists) {
      const d = proposed.data() || {};
      const surface = String(d.surfaceForm || d.phrase || "").trim();
      if (surface && d.archived !== true) {
        owned.push({
          id,
          surfaceForm: surface,
          gloss: d.gloss != null ? String(d.gloss) :
            (d.translation != null ? String(d.translation) : null),
          languageCode: String(d.languageCode || d.language || "General"),
          ...readPracticeMetadata(d, "General", true),
        });
      }
    }
  }

  return owned.filter((item) => item.surfaceForm.length > 0);
}

/**
 * @param {string} uid
 * @return {Promise<object[]>}
 */
async function loadAllOwnedVocabulary(uid) {
  const userRef = admin.firestore().collection("users").doc(uid);
  const items = [];
  const seen = new Set();
  const pushDoc = (id, data, languageCode, proposed = false) => {
    const surface = String(data.surfaceForm || data.phrase || "").trim();
    if (!surface || data.archived === true || seen.has(id)) return;
    seen.add(id);
    items.push({
      id,
      surfaceForm: surface,
      gloss: data.gloss != null ? String(data.gloss) :
        (data.translation != null ? String(data.translation) : null),
      languageCode: String(data.languageCode || data.language || languageCode),
      ...readPracticeMetadata(data, languageCode, proposed),
    });
  };

  const phrases = await userRef.collection("phrases").get();
  phrases.forEach((doc) => pushDoc(doc.id, doc.data() || {}, "General"));
  const collections = await userRef.listCollections();
  for (const col of collections) {
    if (col.id === "phrases") continue;
    if (col.id.endsWith("phrases")) {
      const snap = await col.get();
      const code = col.id.replace(/phrases$/, "") || "General";
      snap.forEach((doc) => pushDoc(doc.id, doc.data() || {}, code));
    }
  }
  const proposed = await userRef.collection("vocabulary").get();
  proposed.forEach((doc) => pushDoc(doc.id, doc.data() || {}, "General", true));
  return items;
}

/**
 * @param {object} data
 * @param {string} collectionCode
 * @param {boolean} proposed
 * @return {object}
 */
function readPracticeMetadata(data, collectionCode, proposed = false) {
  return {
    recordedLanguageCode: storedPracticeLanguage(
        data, collectionCode, proposed,
    ),
    glossLanguage: data.glossLanguage,
    translatedMeanings: data.translatedMeanings,
  };
}

/**
 * @param {string} uid
 * @param {string[]} ids
 * @return {Promise<object[]>}
 */
async function loadMasteryRows(uid, ids) {
  const userRef = admin.firestore().collection("users").doc(uid);
  const rows = [];
  for (const id of ids) {
    const snap = await userRef.collection("mastery").doc(id).get();
    const data = snap.exists ? snap.data() || {} : {};
    rows.push({
      id,
      level: Number(data.level) || 0,
      repetitions: Number(data.repetitions) || 0,
    });
  }
  return rows;
}

/**
 * @param {string} uid
 * @return {Promise<object[]>}
 */
async function loadIntroducedVocabulary(uid) {
  const snap = await admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("introduced_vocabulary")
      .get();
  return snap.docs.map((doc) => ({id: doc.id, ...(doc.data() || {})}));
}

/**
 * Store introduced vocabulary separately from the personal dictionary.
 * @param {string} uid
 * @param {object[]} items
 */
async function writeIntroducedVocabulary(uid, items) {
  const batch = admin.firestore().batch();
  const col = admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("introduced_vocabulary");
  for (const item of items) {
    if (!item || !item.id || !item.surfaceForm) continue;
    batch.set(col.doc(item.id), {
      surfaceForm: item.surfaceForm,
      gloss: item.gloss || null,
      languageCode: item.languageCode || "General",
      example: item.example || "",
      relatedVocabularyIds: item.relatedVocabularyIds || [],
      lifecycle: item.lifecycle || "introduced",
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, {merge: true});
  }
  await batch.commit();
}

/**
 * @param {string} uid
 * @param {string} cacheKey
 */
async function readCache(uid, cacheKey) {
  const snap = await admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("practice_sessions")
      .doc(`cache_${cacheKey}`)
      .get();
  if (!snap.exists) return null;
  const data = snap.data() || {};
  const createdAt = data.createdAt && data.createdAt.toMillis ?
    data.createdAt.toMillis() :
    Number(data.createdAtMs || 0);
  if (!createdAt || Date.now() - createdAt > CACHE_TTL_MS) {
    return null;
  }
  if (!data.exercise || typeof data.exercise !== "object") return null;
  return data.exercise;
}

/**
 * @param {string} uid
 * @param {string} cacheKey
 * @param {object} exercise
 */
async function writeCache(uid, cacheKey, exercise) {
  await admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("practice_sessions")
      .doc(`cache_${cacheKey}`)
      .set({
        exercise,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        createdAtMs: Date.now(),
        kind: "cache",
      }, {merge: true});
}

/**
 * @param {string} uid
 * @param {object} exercise
 */
async function writePracticeSession(uid, exercise) {
  await admin.firestore()
      .collection("users")
      .doc(uid)
      .collection("practice_sessions")
      .doc(exercise.sessionId)
      .set({
        exercise,
        status: "generated",
        // Explicit: AI must never overwrite vocabulary translations.
        vocabularyWrites: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      }, {merge: true});
}

/**
 * @return {string}
 */
function mintSessionId() {
  return `practice_${Date.now()}_${crypto.randomBytes(6).toString("hex")}`;
}

/**
 * @param {object} exercise
 * @return {object}
 */
function withFreshSessionId(exercise) {
  return {
    ...exercise,
    sessionId: mintSessionId(),
  };
}

/**
 * Cache stores content without a sticky session id.
 * @param {object} exercise
 * @return {object}
 */
function stripSessionForCache(exercise) {
  return {
    ...exercise,
    sessionId: "cache_template",
  };
}

/**
 * @param {object} input
 * @return {Promise<object>}
 */
async function generateVocabularyFirstExercise(input) {
  const provider = input.apiKey.startsWith("sk-ant") ? "anthropic" : "openai";
  const context = {
    ...input.languages,
    selected: input.owned,
    introduced: input.introduced,
    plus: input.plus,
    expansionEnabled: input.plan.expansionEnabled,
    plan: input.plan,
  };
  let lastError = null;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const generated = await generateWithLlm(
          input.apiKey,
          input.owned,
          input.promptHint,
          input.plan,
          input.dictionary,
          input.introduced,
          input.languages,
      );
      generated.provider = provider;
      generated.scenario = input.promptHint || generated.scenario || null;
      generated.introduced = sanitizeIntroduced(
          generated.introduced || generated.relatedAfter || [],
          input.dictionary,
          input.introduced,
          input.plan,
          input.languages && input.languages.practiceLanguage,
      );
      generated.teaching = remapTeaching(
          generated.teaching, generated.introduced,
      );
      generated.questions = remapIntroducedQuestions(
          generated.questions, generated.introduced,
      );
      generated.relatedAfter = generated.introduced;
      return validateVocabularyFirstExercise(generated, {
        ...context,
        introduced: [...input.introduced, ...generated.introduced],
      });
    } catch (err) {
      lastError = err;
      console.error("Vocabulary-first LLM attempt failed:", err.message);
    }
  }

  // Keep live practice available from saved vocabulary if the model output
  // cannot be validated. This is not the labelled offline mock.
  console.error(
      "Falling back to saved-vocabulary exercise:",
      lastError && lastError.message,
  );
  const fallback = buildVocabularyFirstExercise({
    ...input.languages,
    selected: input.owned,
    dictionary: input.dictionary,
    introduced: input.introduced,
    plan: input.plan,
    promptHint: input.promptHint,
    provider,
    proposedNew: [],
  });
  return validateVocabularyFirstExercise(fallback, context);
}

/**
 * @param {object[]} candidates
 * @param {object[]} dictionary
 * @param {object[]} introduced
 * @param {object} plan
 * @param {?string} language
 * @return {object[]}
 */
function sanitizeIntroduced(
    candidates, dictionary, introduced, plan, language,
) {
  if (!plan.expansionEnabled) return [];
  const out = [];
  for (const candidate of candidates || []) {
    if (out.length >= plan.newCount) break;
    if (!candidate || !candidate.surfaceForm) continue;
    if (language && practiceLanguageCode(candidate.languageCode) !== language) {
      continue;
    }
    if (isDuplicateCandidate(dictionary, [...introduced, ...out], candidate)) {
      continue;
    }
    out.push({
      id: mintIntroducedId(candidate.surfaceForm, language),
      surfaceForm: String(candidate.surfaceForm).trim(),
      gloss: candidate.gloss ? String(candidate.gloss).trim() : null,
      languageCode: language || candidate.languageCode || "General",
      example: candidate.example ? String(candidate.example).trim() : "",
      relatedVocabularyIds: candidate.relatedVocabularyIds || [],
    });
  }
  return out;
}

/**
 * @param {object[]} teaching
 * @param {object[]} introduced
 * @return {object[]}
 */
function remapTeaching(teaching, introduced) {
  const bySurface = new Map(
      (introduced || []).map((item) =>
        [String(item.surfaceForm || "").trim().toLowerCase(), item]),
  );
  return (teaching || []).map((card) => {
    const match = bySurface.get(
        String(card.surfaceForm || "").trim().toLowerCase(),
    );
    return match ? {...card, vocabularyId: match.id} : card;
  }).filter((card) => card.vocabularyId);
}

/**
 * @param {object[]} questions
 * @param {object[]} introduced
 * @return {object[]}
 */
function remapIntroducedQuestions(questions, introduced) {
  const bySurface = new Map(
      (introduced || []).map((item) =>
        [String(item.surfaceForm || "").trim().toLowerCase(), item]),
  );
  return (questions || []).map((question) => {
    if (question.source !== "introduced" &&
        !String(question.vocabularyId || "").startsWith("intro_")) {
      return question;
    }
    const answer = String(question.correctAnswer || "").trim().toLowerCase();
    const match = [...bySurface.values()].find((item) =>
      item.surfaceForm.trim().toLowerCase() === answer ||
      String(item.gloss || "").trim().toLowerCase() === answer);
    if (!match) return question;
    return {...question, vocabularyId: match.id, source: "introduced"};
  });
}

/**
 * @param {string} apiKey
 * @param {object[]} vocab
 * @param {string} promptHint
 * @param {object} plan
 * @param {object[]} dictionary
 * @param {object[]} introduced
 * @param {?object} languages
 */
async function generateWithLlm(
    apiKey, vocab, promptHint, plan, dictionary, introduced, languages,
) {
  const userPayload = llmUserPayload(
      vocab, promptHint, plan, dictionary, introduced, languages,
  );
  userPayload.schema = {
    sentences: [{index: 0, text: "string", linkedVocabularyIds: ["id"]}],
    questions: [{
      id: "q1",
      vocabularyId: "id",
      type: languages ? "choose_entry|produce_entry" :
        "choose_meaning|choose_entry|produce_entry|type_meaning",
      prompt: "string",
      options: ["..."],
      correctAnswer: languages ? "practice-language surface form" :
        "saved surface form or gloss",
    }],
    teaching: [{
      vocabularyId: "intro_id",
      surfaceForm: "new entry",
      gloss: "translation",
      example: "contextual example",
      pronunciation: "surface form",
    }],
    introduced: [{
      surfaceForm: "new entry",
      gloss: "translation",
      example: "example",
      languageCode: languages ? languages.practiceLanguage : "language code",
    }],
    corrections: [{
      vocabularyId: "saved id",
      original: "stored text",
      suggestion: "corrected text",
      reason: "why",
    }],
  };

  let raw;
  const system = languages ? MULTILINGUAL_PROMPT : LLM_SYSTEM_PROMPT;
  if (apiKey.startsWith("sk-ant")) {
    raw = await callAnthropic(apiKey, system, userPayload);
  } else {
    raw = await callOpenAi(apiKey, system, userPayload);
  }

  const parsed = extractJson(raw);
  parsed.provider = apiKey.startsWith("sk-ant") ? "anthropic" : "openai";
  parsed.configureHint = null;
  parsed.vocabularyMutationAllowed = false;
  return parsed;
}

/**
 * @param {string} apiKey
 * @param {string} system
 * @param {object} userPayload
 */
async function callOpenAi(apiKey, system, userPayload) {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    signal: AbortSignal.timeout(42000),
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${apiKey}`,
    },
    body: JSON.stringify({
      model: process.env.AI_MODEL || "gpt-4o-mini",
      temperature: 0.4,
      response_format: {type: "json_object"},
      messages: [
        {role: "system", content: system},
        {role: "user", content: JSON.stringify(userPayload)},
      ],
    }),
  });
  if (!res.ok) {
    throw new Error(`OpenAI HTTP ${res.status}`);
  }
  const json = await res.json();
  return json.choices && json.choices[0] && json.choices[0].message ?
    json.choices[0].message.content :
    "";
}

/**
 * @param {string} apiKey
 * @param {string} system
 * @param {object} userPayload
 */
async function callAnthropic(apiKey, system, userPayload) {
  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    signal: AbortSignal.timeout(42000),
    headers: {
      "Content-Type": "application/json",
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model: process.env.AI_MODEL || "claude-haiku-4-5-20251001",
      max_tokens: 4096,
      system,
      messages: [
        {role: "user", content: JSON.stringify(userPayload)},
      ],
    }),
  });
  if (!res.ok) {
    throw new Error(`Anthropic HTTP ${res.status}`);
  }
  const json = await res.json();
  const blocks = Array.isArray(json.content) ? json.content : [];
  return blocks.map((b) => b.text || "").join("\n");
}

/**
 * @param {string} raw
 * @return {object}
 */
function extractJson(raw) {
  if (!raw || typeof raw !== "string") {
    throw new Error("Empty LLM response");
  }
  const trimmed = raw.trim();
  try {
    return JSON.parse(trimmed);
  } catch (_) {
    const start = trimmed.indexOf("{");
    const end = trimmed.lastIndexOf("}");
    if (start >= 0 && end > start) {
      return JSON.parse(trimmed.slice(start, end + 1));
    }
    throw new Error("LLM response was not JSON");
  }
}
