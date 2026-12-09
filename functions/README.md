# Lingulia Cloud Functions

## `generatePractice` (Phase 8)

Authenticated callable that builds linked-sentence AI practice for owned vocabulary.

### Secrets

Set **`AI_API_KEY`** as a Firebase Functions secret (OpenAI `sk-…` or Anthropic `sk-ant-…`). Do **not** commit keys.

```bash
firebase functions:secrets:set AI_API_KEY
firebase deploy --only functions:generatePractice
```

If the secret is missing, the function still succeeds with a **deterministic mock** provider and a `configureHint` telling clients to configure `AI_API_KEY`.

### Behaviour

- Requires Firebase Auth
- Validates vocabulary ownership (proposed `vocabulary` + legacy `*phrases`)
- Structured LLM prompt + JSON validation when a key is present
- Caches exercises under `users/{uid}/practice_sessions/cache_*`
- Rate limit: 20 generations / user / hour
- **Never writes vocabulary translations**
