# Lingulia Cloud Functions

## `generatePractice` (Phase 8)

Authenticated callable that builds linked-sentence AI practice for owned vocabulary.

### Secrets

Use an **OpenAI API project key** (recommended; default model `gpt-4o-mini`):

1. Sign in to the [OpenAI Platform](https://platform.openai.com/) and select or create a project. Enable API billing and confirm that project can use `gpt-4o-mini`. A ChatGPT subscription does not fund the API.
2. Open the project's [API keys page](https://platform.openai.com/api-keys), choose **Create new secret key**, and grant the key permission to write to Chat Completions if using restricted permissions. Copy the secret when it is displayed.
3. From the repository root, with Firebase project access, store the key as **`AI_API_KEY`** and deploy the callable to `central-octane-440120-e8`. Paste the key only into the Firebase CLI prompt, not chat, shell arguments, or the repo.

```bash
npx -y firebase-tools@latest functions:secrets:set AI_API_KEY --project central-octane-440120-e8
npx -y firebase-tools@latest deploy --only functions:generatePractice --project central-octane-440120-e8
```

An [Anthropic Console](https://console.anthropic.com/settings/keys) API key (`sk-ant-…`) also works under the same secret name; enable Anthropic API billing first. Its default model is `claude-haiku-4-5-20251001`. `AI_MODEL` can override the default for the chosen provider.

The callable is deployed in `us-central1`. Missing configuration or provider failure is visible in the app. Users can explicitly choose the labelled offline mock, but it never replaces live results silently.

### Behaviour

- Requires Firebase Auth
- Validates vocabulary ownership (legacy `*phrases` SoT first, then proposed `vocabulary`)
- Structured LLM prompt + JSON validation; invalid output returns a service error
- Cloze sentences (blanks) so answers are not revealed upfront
- Caches exercises under `users/{uid}/practice_sessions/cache_*` (keyed by vocab content, scenario and provider); the app also keeps a per-account library on the current device for replay without a request
- Fresh session ID per attempt (including cache hits)
- Rate limit: 20 generations / user / hour in `users/{uid}/_server/ai_practice_rate` (client writes denied)
- **Never writes vocabulary translations**
