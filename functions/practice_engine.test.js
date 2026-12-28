const assert = require("node:assert/strict");
const {test} = require("node:test");
const {
  classifyEntry,
  expansionPlan,
  isDuplicateCandidate,
  buildVocabularyFirstExercise,
  validateVocabularyFirstExercise,
  cacheKeyFor,
  llmUserPayload,
  practiceGloss,
  practiceLanguageCode,
  storedPracticeLanguage,
  practiceCollectionCode,
  loadCollectionVocabulary,
} = require("./practice_engine");

const mesa = {
  id: "mesa",
  surfaceForm: "Una mesa para tres, por favor.",
  gloss: "A table for three, please.",
  languageCode: "ES",
};
const hola = {
  id: "hola",
  surfaceForm: "hola",
  gloss: "hello",
  languageCode: "ES",
};

const languages = {mainLanguage: "FR", practiceLanguage: "ES"};

test("multilingual instructions and fallback keep the answer direction", () => {
  const saved = {...hola, gloss: "bonjour"};
  const selected = [saved];
  const plan = expansionPlan({selectedCount: 1});
  const payload = llmUserPayload(selected, "Courses", plan, [], [], languages);
  assert.equal(payload.mainLanguage, "FR");
  assert.equal(payload.practiceLanguage, "ES");
  const context = {...languages, selected};
  const fallback = buildVocabularyFirstExercise({
    ...context, promptHint: "Courses",
  });
  const validated = validateVocabularyFirstExercise(fallback, context);
  assert.equal(validated.questions[0].prompt, "“bonjour” → …");
  assert.equal(validated.questions[0].correctAnswer, "hola");
  assert.equal(validated.practiceLanguage, "ES");
  assert.equal(validated.mainLanguage, "FR");
  const wrongAnswer = {...fallback.questions[0], correctAnswer: "bonjour"};
  assert.throws(() => validateVocabularyFirstExercise({
    ...fallback, questions: [wrongAnswer],
  }, context), /Correct answer must match/);
  const wrongChoice = {...fallback.questions[0], options: ["hola", "bonjour"]};
  assert.throws(() => validateVocabularyFirstExercise({
    ...fallback, questions: [wrongChoice],
  }, context), /Options must come from allowed vocabulary/);
  assert.throws(() => validateVocabularyFirstExercise(fallback, {
    ...context,
    selected: [...selected, {...mesa, languageCode: "IT"}],
  }), /Selected vocabulary must be in the practice language/);
});

test("multilingual caches separate pair, words, scenario and legacy content",
    () => {
      const key = (vocab, hint, pair) =>
        cacheKeyFor(vocab, hint, "openai", false, false, pair);
      const selected = [hola, mesa];
      const original = key(selected, "Shopping", languages);
      assert.equal(original, key([mesa, hola], "Shopping", languages));
      assert.notEqual(original, key([hola], "Shopping", languages));
      assert.notEqual(original, key(selected, "Travelling", languages));
      assert.notEqual(original, key(selected, "Shopping", null));
      assert.notEqual(original, key(selected, "Shopping", {
        ...languages, mainLanguage: "EN",
      }));
      assert.notEqual(original, key(selected, "Shopping", {
        ...languages, practiceLanguage: "PT",
      }));
    });

test("fallback cues use only the saved meaning in the main language", () => {
  assert.equal(practiceLanguageCode(" fr_ca "), "FR-CA");
  assert.equal(practiceLanguageCode("General"), null);
  assert.equal(practiceLanguageCode("und"), null);
  assert.equal(practiceGloss(hola, "FR"), null);
  assert.equal(practiceGloss({...hola, glossLanguage: "EN"}, "FR"), null);
  assert.equal(practiceGloss({
    ...hola,
    glossLanguage: "en",
    translatedMeanings: {fr: "bonjour"},
  }, "FR"), "bonjour");
});

test("stored phrase metadata wins over a legacy collection tag", () => {
  assert.equal(storedPracticeLanguage({
    phrase: "Bonjour", language: "ES", languageCode: "fr",
  }, "ES"), "FR");
  assert.equal(storedPracticeLanguage({
    phrase: "Bonjour", language: "General", phraseLanguageCode: "DE",
    languageCode: "fr",
  }, "General"), "DE");
  assert.equal(storedPracticeLanguage({
    phrase: "Perro", language: "FR",
  }, "General"), "FR");
  assert.equal(storedPracticeLanguage({
    phrase: "Perro", language: "General",
  }, "General"), null);
});

test("collection practice reads the chosen documents without requiring tags",
    async () => {
      assert.equal(practiceCollectionCode("ES"), "ES");
      assert.equal(practiceCollectionCode("General"), "General");
      assert.equal(practiceCollectionCode("MUL"), "MUL");
      assert.equal(practiceCollectionCode("users/other/phrases"), null);
      const collections = {
        ESphrases: {same: {phrase: "Hola"}},
        phrases: {
          same: {phrase: "Hello"},
          inferred: {phrase: "Buenos días"},
          assigned: {phrase: "Bonjour", phraseLanguageCode: "FR"},
          archived: {phrase: "Archived", archived: true},
        },
        ENphrases: {outside: {phrase: "Outside"}},
      };
      const userRef = {
        collection: (bucket) => ({
          doc: (id) => {
            const data = (collections[bucket] || {})[id];
            return {
              get: async () => ({exists: data != null, data: () => data}),
            };
          },
        }),
      };
      const items = await loadCollectionVocabulary(
          userRef,
          ["same", "inferred", "assigned", "archived", "outside"],
          "ES",
          new Set(["inferred", "assigned", "archived"]),
      );
      assert.deepEqual(items.map((item) => item.surfaceForm),
          ["Hola", "Buenos días", "Bonjour"]);
      assert.deepEqual(items.map((item) => item.assignedLanguageCode),
          [null, null, "FR"]);
      const general = await loadCollectionVocabulary(
          userRef, ["same", "outside"], "General", new Set(),
      );
      assert.deepEqual(general.map((item) => item.surfaceForm), ["Hello"]);
    });

test("classifies words, phrases, and sentences", () => {
  assert.equal(classifyEntry("hola"), "word");
  assert.equal(classifyEntry("por favor"), "phrase");
  assert.equal(classifyEntry("Una mesa para tres, por favor."), "sentence");
});

test("free users stay on saved vocabulary", () => {
  const plan = expansionPlan({
    plus: false,
    expansionEnabled: true,
    selectedCount: 4,
    averageMastery: 8,
  });
  assert.equal(plan.expansionEnabled, false);
  assert.equal(plan.newCount, 0);
});

test("plus expansion starts near 90/10 and can be turned off", () => {
  const beginner = expansionPlan({
    plus: true,
    expansionEnabled: true,
    selectedCount: 8,
    averageMastery: 0,
  });
  assert.equal(beginner.level, "beginner");
  assert.equal(beginner.newCount, 1);

  const struggle = expansionPlan({
    plus: true,
    expansionEnabled: true,
    selectedCount: 8,
    averageMastery: 1,
    practiced: true,
  });
  assert.equal(struggle.newCount, 0);

  const off = expansionPlan({
    plus: true,
    expansionEnabled: false,
    selectedCount: 8,
    averageMastery: 8,
  });
  assert.equal(off.newCount, 0);
});

test("duplicate introduced vocabulary is rejected", () => {
  assert.equal(isDuplicateCandidate([mesa], [], {
    surfaceForm: "Una mesa para tres, por favor.",
  }), true);
  assert.equal(isDuplicateCandidate([mesa], [], {
    surfaceForm: "La cuenta, por favor.",
  }), false);
});

test("saved sentence stays answerable from that entry", () => {
  const exercise = buildVocabularyFirstExercise({
    selected: [mesa, hola],
    promptHint: "Ordering at a restaurant",
    plan: expansionPlan({plus: false, selectedCount: 2}),
  });
  const validated = validateVocabularyFirstExercise(exercise, {
    selected: [mesa, hola],
    plus: false,
    expansionEnabled: false,
  });
  assert.equal(validated.vocabularyMutationAllowed, false);
  assert.equal(validated.questions.length, 2);
  const sentence = validated.questions.find((q) => q.vocabularyId === "mesa");
  assert.equal(sentence.entryKind, "sentence");
  assert.equal(sentence.correctAnswer, mesa.surfaceForm);
  assert.equal(validated.introduced.length, 0);
});

test("plus expansion teaches new vocabulary before asking", () => {
  const plan = expansionPlan({
    plus: true,
    expansionEnabled: true,
    selectedCount: 2,
    averageMastery: 2,
  });
  const exercise = buildVocabularyFirstExercise({
    selected: [mesa, hola],
    dictionary: [mesa, hola],
    plan,
    proposedNew: [{
      surfaceForm: "La cuenta, por favor.",
      gloss: "The bill, please.",
      example: "After dinner: La cuenta, por favor.",
      languageCode: "ES",
    }],
  });
  const validated = validateVocabularyFirstExercise(exercise, {
    selected: [mesa, hola],
    plus: true,
    expansionEnabled: true,
    plan,
  });
  assert.equal(validated.teaching.length, 1);
  const introduced = validated.questions.find((q) => q.source === "introduced");
  assert.ok(introduced);
  assert.equal(introduced.teachFirst, true);
  assert.equal(introduced.correctAnswer, "The bill, please.");
});

test("fallback ignores a conflicting scenario when forming a question", () => {
  const scenario = "Ask for a table for two.";
  const exercise = buildVocabularyFirstExercise({
    selected: [mesa, hola],
    promptHint: scenario,
  });
  assert.equal(exercise.scenario, scenario);
  assert.match(exercise.questions[0].prompt, /for three/);
  assert.doesNotMatch(exercise.questions[0].prompt, /for two/);
  assert.doesNotMatch(exercise.sentences[0].text, /for two/);
  assert.equal(exercise.questions[0].correctAnswer, mesa.surfaceForm);
});

test("fallback uses the saved text when no translation exists", () => {
  const exercise = buildVocabularyFirstExercise({
    selected: [{...mesa, gloss: null}],
  });
  assert.ok(exercise.sentences[0].text.includes(mesa.surfaceForm));
  assert.equal(exercise.questions[0].type, "produce_entry");
  assert.equal(exercise.questions[0].correctAnswer, mesa.surfaceForm);
});

test("validation rejects unsaved answers for free users", () => {
  const exercise = buildVocabularyFirstExercise({
    selected: [hola],
    plan: expansionPlan({plus: false, selectedCount: 1}),
  });
  exercise.questions[0].correctAnswer = "adiós";
  assert.throws(() => validateVocabularyFirstExercise(exercise, {
    selected: [hola],
    plus: false,
  }), /Correct answer must match/);
});
