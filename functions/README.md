# Lingulia Cloud Functions

## `generateMultilingualPractice` and `generatePractice`

Authenticated callable that builds vocabulary-first AI practice for owned dictionary entries.

New clients use `generateMultilingualPractice` with the user's `mainLanguage`
and the selected `practiceLanguage`. Questions use the main language; answers
and options use the practice language. The server verifies each selected word
belongs to that language before reserving credits. The original
`generatePractice` callable remains available to older clients.

### Secrets

Use an **OpenAI API project key** (recommended; default model `gpt-4o-mini`):

1. Sign in to the [OpenAI Platform](https://platform.openai.com/) and select or create a project. Enable API billing and confirm that project can use `gpt-4o-mini`. A ChatGPT subscription does not fund the API.
2. Open the project's [API keys page](https://platform.openai.com/api-keys), choose **Create new secret key**, and grant the key permission to write to Chat Completions if using restricted permissions. Copy the secret when it is displayed.
3. From the repository root, with Firebase project access, store the key as **`AI_API_KEY`** and deploy the callable to `central-octane-440120-e8`. Paste the key only into the Firebase CLI prompt, not chat, shell arguments, or the repo.

```bash
npx -y firebase-tools@latest functions:secrets:set AI_API_KEY --project central-octane-440120-e8
npx -y firebase-tools@latest deploy --only functions:generateMultilingualPractice,functions:getBillingStatus --project central-octane-440120-e8
```

An [Anthropic Console](https://console.anthropic.com/settings/keys) API key (`sk-ant-…`) also works under the same secret name; enable Anthropic API billing first. Its default model is `claude-haiku-4-5-20251001`. `AI_MODEL` can override the default for the chosen provider.

The callable is deployed in `us-central1`. Missing configuration or provider failure is visible in the app. Users can explicitly choose the labelled offline mock, but it never replaces live results silently.

### Behaviour

- Requires Firebase Auth
- Validates vocabulary ownership (legacy `*phrases` SoT first, then proposed `vocabulary`)
- Selects saved vocabulary first, then builds a question around that entry
- Free users practise only saved dictionary vocabulary
- Plus Adaptive Vocabulary Expansion is enforced from the billing ledger; clients cannot grant it
- New vocabulary is stored in `introduced_vocabulary`, never written into the dictionary
- Structured LLM prompt + JSON validation; unsafe model output is regenerated or replaced with a saved-vocabulary exercise
- Caches exercises under `users/{uid}/practice_sessions/cache_*` (keyed by language pair, vocab content, scenario and provider); the app also keeps a per-account library on the current device for replay without a request
- Fresh session ID per attempt (including cache hits)
- Rate limit: 20 generations / user / hour in `users/{uid}/_server/ai_practice_rate` (client writes denied)
- **Never writes vocabulary translations**

## Billing and AI credits

`getBillingStatus` returns the authenticated user's package, used and remaining
credits, purchased balance, ad-free flag, and UTC reset date. It can be
deployed on its own with `--only functions:getBillingStatus`. All users start
on Free (5 credits per UTC calendar month); a server-granted Plus entitlement
uses 100.

`syncStorePurchases` verifies the signed-in user against RevenueCat when
`REVENUECAT_SECRET_KEY` is present in the Functions environment. The secret
stays on the server. Credit packs are granted once per store transaction id.

The ledger is private under `users/{uid}/_server/ai_billing`. Generating a new
practice session reserves one credit. Replaying a cached exercise does not
consume a credit. A failed generation releases it; an interrupted
invocation's hold expires after five minutes. The existing per-user hourly
rate limit still applies. Standard translation, saved exercise replay and the
offline Sentence Builder do not use AI credits.

Run `node --test ai_credits.test.js` from `functions/` to verify the ledger.

Standard translation still uses the existing Google Translate path. Adding
the current ML Kit plugin needs a separate platform upgrade: the plugin
requires Flutter 3.44 / Dart 3.12, iOS 15.0, and Android compile SDK 36.
The app's current Dart constraint starts at 3.5.4, iOS target is 14.0, and
Android configuration uses older compile SDKs. Validate native translation
on compatible iOS and Android devices before switching the default path.
