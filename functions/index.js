const {onRequest, onCall, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const admin = require("firebase-admin");
const crypto = require("crypto");

admin.initializeApp();

const aiApiKey = defineSecret("AI_API_KEY");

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

/**
 * AI Practice Engine — callable `generatePractice`.
 *
 * Auth required. Validates vocabulary ownership. Never writes vocabulary
 * translations. Uses secret AI_API_KEY when present; otherwise a deterministic
 * mock provider so local/dev UI still works (configure AI_API_KEY path).
 */
exports.generatePractice = onCall({
  secrets: [aiApiKey],
  timeoutSeconds: 60,
  memory: "256MiB",
}, async (request) => {
  if (!request.auth || !request.auth.uid) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }

  const uid = request.auth.uid;
  const data = request.data || {};

  // Throttle before expensive work.
  await enforceRateLimit(uid);

  if (Array.isArray(data.vocabularyIds) &&
      data.vocabularyIds.length > MAX_RAW_VOCAB_IDS) {
    throw new HttpsError(
        "invalid-argument",
        `vocabularyIds must have at most ${MAX_RAW_VOCAB_IDS} raw entries.`,
    );
  }

  const vocabularyIds = normalizeIdList(data.vocabularyIds);
  const promptHint = typeof data.promptHint === "string" ?
    data.promptHint.trim().slice(0, 240) :
    "";
  const forceRefresh = data.forceRefresh === true;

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

  const owned = await loadOwnedVocabulary(uid, vocabularyIds);
  if (owned.length !== vocabularyIds.length) {
    throw new HttpsError(
        "permission-denied",
        "One or more vocabulary items are not owned by this user.",
    );
  }

  // Never mutate vocabulary docs — read-only ownership check above.
  const apiKey = (aiApiKey.value() || process.env.AI_API_KEY || "").trim();
  const providerMode = apiKey ?
    (apiKey.startsWith("sk-ant") ? "anthropic" : "openai") :
    "mock";
  const cacheKey = cacheKeyFor(owned, promptHint, providerMode);

  if (!forceRefresh) {
    const cached = await readCache(uid, cacheKey);
    if (cached) {
      const attempt = withFreshSessionId(cached);
      await writePracticeSession(uid, attempt);
      return {
        ...attempt,
        cached: true,
      };
    }
  }

  let exercise;
  if (!apiKey) {
    exercise = buildMockExercise(owned, promptHint, {
      configureHint:
        "configure AI_API_KEY — set the Firebase Functions secret " +
        "AI_API_KEY (OpenAI or Anthropic) then redeploy generatePractice.",
      provider: "mock",
    });
  } else {
    try {
      exercise = await generateWithLlm(apiKey, owned, promptHint);
      exercise = validateExercise(exercise, owned);
    } catch (err) {
      console.error("LLM generatePractice failed; falling back to mock", err);
      exercise = buildMockExercise(owned, promptHint, {
        configureHint:
          "AI provider call failed; using deterministic mock. " +
          "Check AI_API_KEY and provider quotas.",
        provider: "mock_fallback",
      });
    }
  }

  const validated = validateExercise(exercise, owned);
  const attempt = withFreshSessionId(validated);
  // Session first, then cache — cache hits also rewrite session records.
  await writePracticeSession(uid, attempt);
  await writeCache(uid, cacheKey, stripSessionForCache(attempt));

  return {
    ...attempt,
    cached: false,
  };
});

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
    if (!id || seen.has(id)) continue;
    seen.add(id);
    out.push(id);
  }
  return out;
}

/**
 * @param {object[]} owned
 * @param {string} promptHint
 * @param {string} providerMode
 * @return {string}
 */
function cacheKeyFor(owned, promptHint, providerMode) {
  const parts = owned
      .map((v) => [
        v.id,
        String(v.surfaceForm || ""),
        String(v.gloss || ""),
        String(v.languageCode || ""),
      ].join("\u001f"))
      .sort();
  const material = [
    providerMode,
    promptHint,
    ...parts,
  ].join("\u001e");
  return crypto
      .createHash("sha256")
      .update(material)
      .digest("hex")
      .slice(0, 32);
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
      if (surface) {
        owned.push({
          id,
          surfaceForm: surface,
          gloss: d.translation != null ? String(d.translation) : null,
          languageCode: String(d.language || "General"),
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
      if (!surface) continue;
      found = {
        id,
        surfaceForm: surface,
        gloss: d.translation != null ? String(d.translation) : null,
        languageCode: String(d.language || code),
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
      if (surface) {
        owned.push({
          id,
          surfaceForm: surface,
          gloss: d.gloss != null ? String(d.gloss) :
            (d.translation != null ? String(d.translation) : null),
          languageCode: String(d.languageCode || d.language || "General"),
        });
      }
    }
  }

  return owned.filter((item) => item.surfaceForm.length > 0);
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
 * Cloze blank for a surface form (case-insensitive whole-word-ish replace).
 * @param {string} text
 * @param {string} surface
 * @return {string}
 */
function blankSurface(text, surface) {
  if (!surface) return text;
  const escaped = surface.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return text.replace(new RegExp(escaped, "gi"), "____");
}

/**
 * Deterministic mock linked-sentence exercise for local/dev.
 * @param {object[]} vocab
 * @param {string} promptHint
 * @param {object} opts
 * @return {object}
 */
function buildMockExercise(vocab, promptHint, opts = {}) {
  const sessionId = mintSessionId();
  const sentences = [];
  const questions = [];

  vocab.forEach((item, index) => {
    const word = item.surfaceForm;
    const gloss = (item.gloss && String(item.gloss).trim()) || "meaning";
    const sentenceText =
      `In everyday use, ____ fits naturally — ` +
      `think of it as relating to ${gloss}.` +
      (promptHint ? ` (${promptHint})` : "");
    sentences.push({
      index,
      text: sentenceText,
      linkedVocabularyIds: [item.id],
    });

    const distractors = vocab
        .filter((v) => v.id !== item.id)
        .map((v) => v.surfaceForm)
        .slice(0, 3);
    while (distractors.length < 3) {
      distractors.push(`option_${distractors.length + 1}`);
    }
    const options = shuffleDeterministic(
        [word, ...distractors],
        `${sessionId}:${item.id}`,
    );

    questions.push({
      id: `q_${index}_${item.id}`,
      vocabularyId: item.id,
      sentenceIndex: index,
      type: "multiple_choice",
      prompt: "Which vocabulary word completes the blank in sentence " +
        `${index + 1}?`,
      options,
      correctAnswer: word,
      blankLabel: word,
    });
  });

  // Bridge cloze: blanks both words; ask for the first by gloss/order.
  if (vocab.length >= 2) {
    const a = vocab[0];
    const b = vocab[1];
    const bridgeIndex = sentences.length;
    const aGloss = (a.gloss && String(a.gloss).trim()) || "the first idea";
    const bGloss = (b.gloss && String(b.gloss).trim()) || "the second idea";
    sentences.push({
      index: bridgeIndex,
      text:
        "Linking your words: first think of ____ " +
        `(${aGloss}), then connect it with ____ (${bGloss}).`,
      linkedVocabularyIds: [a.id, b.id],
    });
    questions.push({
      id: `q_bridge_${a.id}_${b.id}`,
      vocabularyId: a.id,
      sentenceIndex: bridgeIndex,
      type: "fill_blank",
      prompt: "Type the word for the first blank in sentence " +
        `${bridgeIndex + 1} (${aGloss}).`,
      options: [],
      correctAnswer: a.surfaceForm,
      blankLabel: a.surfaceForm,
    });
  }

  return {
    sessionId,
    provider: opts.provider || "mock",
    configureHint: opts.configureHint || null,
    vocabulary: vocab.map((v) => ({
      id: v.id,
      surfaceForm: v.surfaceForm,
      gloss: v.gloss,
      languageCode: v.languageCode,
    })),
    sentences,
    questions,
    // Contract: client must not write these back onto vocabulary docs.
    vocabularyMutationAllowed: false,
  };
}

/**
 * @param {string[]} items
 * @param {string} seed
 * @return {string[]}
 */
function shuffleDeterministic(items, seed) {
  const arr = [...items];
  let h = 0;
  for (let i = 0; i < seed.length; i++) {
    h = ((h << 5) - h) + seed.charCodeAt(i);
    h |= 0;
  }
  for (let i = arr.length - 1; i > 0; i--) {
    h = (h * 1664525 + 1013904223) | 0;
    const j = Math.abs(h) % (i + 1);
    const tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
  }
  return arr;
}

/**
 * @param {string} apiKey
 * @param {object[]} vocab
 * @param {string} promptHint
 */
async function generateWithLlm(apiKey, vocab, promptHint) {
  const schemaHint = {
    sessionId: "string",
    provider: "openai|anthropic",
    sentences: [
      {
        index: 0,
        text: "sentence with ____ blank for the target word",
        linkedVocabularyIds: ["id"],
      },
    ],
    questions: [
      {
        id: "q1",
        vocabularyId: "id",
        sentenceIndex: 0,
        type: "multiple_choice|fill_blank",
        prompt: "question",
        options: ["a", "b", "c", "d"],
        correctAnswer: "exact surface form",
        blankLabel: "surface form",
      },
    ],
  };

  const system =
    "You generate language-learning linked-sentence practice. " +
    "Return ONLY valid JSON matching the schema. " +
    "Use the learner's vocabulary surface forms exactly in answers. " +
    "Do not invent new translations for the vocabulary list and do not " +
    "suggest overwriting existing glosses. " +
    "Create 1 short contextual sentence per word with the target replaced " +
    "by ____ (do not reveal the answer in the sentence text), plus one " +
    "bridging sentence that links at least two words with blanks. " +
    "Each selected vocabularyId must appear in at least one question. " +
    "correctAnswer must equal the item's surfaceForm exactly.";

  const userPayload = {
    vocabulary: vocab,
    promptHint: promptHint || null,
    schema: schemaHint,
  };

  let raw;
  if (apiKey.startsWith("sk-ant")) {
    raw = await callAnthropic(apiKey, system, userPayload);
  } else {
    raw = await callOpenAi(apiKey, system, userPayload);
  }

  const parsed = extractJson(raw);
  parsed.provider = apiKey.startsWith("sk-ant") ? "anthropic" : "openai";
  parsed.configureHint = null;
  parsed.vocabulary = vocab.map((v) => ({
    id: v.id,
    surfaceForm: v.surfaceForm,
    gloss: v.gloss,
    languageCode: v.languageCode,
  }));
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
    const text = await res.text();
    throw new Error(`OpenAI ${res.status}: ${text.slice(0, 200)}`);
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
    headers: {
      "Content-Type": "application/json",
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model: process.env.AI_MODEL || "claude-3-5-haiku-latest",
      max_tokens: 2048,
      system,
      messages: [
        {role: "user", content: JSON.stringify(userPayload)},
      ],
    }),
  });
  if (!res.ok) {
    const text = await res.text();
    throw new Error(`Anthropic ${res.status}: ${text.slice(0, 200)}`);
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

/**
 * Validate / normalize exercise against owned vocabulary.
 * @param {object} exercise
 * @param {object[]} owned
 * @return {object}
 */
function validateExercise(exercise, owned) {
  if (!exercise || typeof exercise !== "object") {
    throw new Error("Invalid exercise payload.");
  }
  const byId = new Map(owned.map((v) => [v.id, v]));
  const sentences = Array.isArray(exercise.sentences) ?
    exercise.sentences.map((s, index) => {
      const linked = normalizeIdList(s.linkedVocabularyIds)
          .filter((id) => byId.has(id));
      let text = String(s.text || "").trim();
      // Defense: blank any owned surface forms that leaked into the sentence.
      for (const id of linked) {
        text = blankSurface(text, byId.get(id).surfaceForm);
      }
      return {
        index: typeof s.index === "number" ? s.index : index,
        text,
        linkedVocabularyIds: linked,
      };
    }).filter((s) => s.text.length > 0) :
    [];

  if (sentences.length === 0) {
    throw new Error("Exercise missing sentences.");
  }

  const validSentenceIndexes = new Set(sentences.map((s) => s.index));
  const fallbackSentenceIndex = sentences[0].index;

  const questions = Array.isArray(exercise.questions) ?
    exercise.questions.map((q, index) => {
      const vocabularyId = String(q.vocabularyId || "");
      if (!byId.has(vocabularyId)) return null;
      const surface = byId.get(vocabularyId).surfaceForm;
      const type = q.type === "fill_blank" ? "fill_blank" : "multiple_choice";
      let options = Array.isArray(q.options) ?
        q.options.map((o) => String(o)).filter((o) => o.trim().length > 0) :
        [];
      // Verified answers must match owned surface form — never provider invent.
      const correctAnswer = surface;
      if (type === "multiple_choice") {
        const others = [...new Set(options.filter((o) => o !== correctAnswer))];
        options = [correctAnswer, ...others].slice(0, 6);
        if (options.length < 2) {
          options = [correctAnswer, `${correctAnswer}?`];
        }
      }
      let sentenceIndex = typeof q.sentenceIndex === "number" ?
        q.sentenceIndex :
        fallbackSentenceIndex;
      if (!validSentenceIndexes.has(sentenceIndex)) {
        sentenceIndex = fallbackSentenceIndex;
      }
      return {
        id: String(q.id || `q_${index}`),
        vocabularyId,
        sentenceIndex,
        type,
        prompt: String(q.prompt || "Answer using your vocabulary.").trim(),
        options,
        correctAnswer,
        blankLabel: surface,
      };
    }).filter(Boolean) :
    [];

  if (questions.length === 0) {
    throw new Error("Exercise missing valid questions.");
  }

  const covered = new Set(questions.map((q) => q.vocabularyId));
  for (const item of owned) {
    if (!covered.has(item.id)) {
      throw new Error(
          `Exercise missing question for vocabularyId ${item.id}`,
      );
    }
  }

  return {
    sessionId: mintSessionId(),
    provider: String(exercise.provider || "unknown"),
    configureHint: exercise.configureHint ?
      String(exercise.configureHint) :
      null,
    vocabulary: owned.map((v) => ({
      id: v.id,
      surfaceForm: v.surfaceForm,
      gloss: v.gloss,
      languageCode: v.languageCode,
    })),
    sentences,
    questions,
    vocabularyMutationAllowed: false,
  };
}
