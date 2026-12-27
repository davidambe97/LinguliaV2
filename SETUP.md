# Lingulia local API setup

Public SDK keys and AdMob IDs stay out of Git. Copy the example file, paste values locally, and pass the file as dart-defines. Never put `REVENUECAT_SECRET_KEY` or `AI_API_KEY` in Flutter, chat, or the repo.

Firebase project: `central-octane-440120-e8`

Store IDs:

- iOS bundle: `davidambe.tsp.languageLearning`
- Android package: `davidambe.tsp.language_learning`

RevenueCat entitlements: `plus`, `ad_free`

RevenueCat products:

- `lingulia_plus_monthly`
- `lingulia_remove_ads`
- `lingulia_ai_credits_50`

Ad banners exist only on Translate and Games Hub.

## 1. Flutter public config

```bash
cp monetization.example.json monetization.local.json
```

Fill `monetization.local.json` with:

- `REVENUECAT_TEST_API_KEY` — Test Store public SDK key (`test_…`)
- `REVENUECAT_APPLE_API_KEY` — Apple public SDK key (`appl_…`)
- `REVENUECAT_GOOGLE_API_KEY` — Google public SDK key (`goog_…`)
- `ADMOB_ANDROID_APP_ID` / `ADMOB_IOS_APP_ID`
- `ADMOB_TRANSLATE_BANNER_ANDROID` / `ADMOB_TRANSLATE_BANNER_IOS`
- `ADMOB_GAMES_BANNER_ANDROID` / `ADMOB_GAMES_BANNER_IOS`

`monetization.local.json` is gitignored. Empty AdMob fields keep Google's official sample IDs.

```bash
flutter run --dart-define-from-file=monetization.local.json
```

Debug builds use the Test Store key when it is set. Release builds use only the Apple or Google public SDK key.

## 2. Native AdMob app IDs

Banner unit IDs come from the dart-define file. Each native SDK also needs the platform **app** ID at build time.

Android reads `ADMOB_ANDROID_APP_ID` from `monetization.local.json` during Gradle.

iOS reads `ios/Flutter/AdMob.local.xcconfig`. After filling the JSON file:

```bash
bash tool/apply_local_admob.sh
```

## 3. Firebase platform files

These files are gitignored and must be present locally:

- `ios/Runner/GoogleService-Info.plist` with bundle `davidambe.tsp.languageLearning`
- `android/app/google-services.json` with package `davidambe.tsp.language_learning`

## 4. Functions secrets and deploy

Paste each secret only into the Firebase CLI prompt.

```bash
npx -y firebase-tools@latest login
npx -y firebase-tools@latest functions:secrets:set AI_API_KEY --project central-octane-440120-e8
npx -y firebase-tools@latest functions:secrets:set REVENUECAT_SECRET_KEY --project central-octane-440120-e8
npx -y firebase-tools@latest deploy --only functions:generatePractice,functions:getBillingStatus,functions:syncStorePurchases --project central-octane-440120-e8
```

`generatePractice` needs `AI_API_KEY`. `syncStorePurchases` needs `REVENUECAT_SECRET_KEY`. `getBillingStatus` needs neither secret.

Use an OpenAI project key for `AI_API_KEY` (default model `gpt-4o-mini`). An Anthropic key also works under the same secret name. Details: `functions/README.md`.
