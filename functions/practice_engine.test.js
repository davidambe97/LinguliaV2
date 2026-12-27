const assert = require("node:assert/strict");
const {test} = require("node:test");
const {
  classifyEntry,
  expansionPlan,
  isDuplicateCandidate,
  buildVocabularyFirstExercise,
  validateVocabularyFirstExercise,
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
