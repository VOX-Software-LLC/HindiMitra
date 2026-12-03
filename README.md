<p align="center">
  <img src="docs/hindimitra-tile.png" alt="HindiMitra app icon" width="220" />
</p>

<h1 align="center">HindiMitra</h1>

<p align="center">
  <b>Your friend for learning to read and write Hindi.</b><br/>
  हिन्दी पढ़ना और लिखना सीखो — trace letters, read stories, earn rewards.
</p>

<p align="center">
  Flutter · Dart 3.4+ · Android · iOS · Web · Firebase
</p>

---

HindiMitra (*mitra* = friend) is a Flutter app that teaches children the Devanagari script through guided
letter tracing, handwriting grading, quizzes, flashcards, story read-along and games, with a Parent Hub for
grown-ups. It began as a Flutter port of the React Native (Expo) app *Hindi Sikho* and keeps its "Little Hindi"
look: cream `#FCF9EE`, marigold `#EE9A4C`, violet `#6E4EDF`, solid offset "toy" shadows, and Baloo 2 / Nunito /
Tiro Devanagari Hindi fonts.

Developed by **Vox Software LLC** · Made in India 🇮🇳

> 📋 **Full feature tree:** [docs/FEATURES.md](docs/FEATURES.md) maps every feature in the app and explains what
> each one actually does.

## Contents

- [Status at a glance](#status-at-a-glance)
- [What has been built so far](#what-has-been-built-so-far)
- [Features](#features)
- [How the app flows](#how-the-app-flows)
- [Accounts, cloud and backup](#accounts-cloud-and-backup)
- [Handwriting grading](#handwriting-grading)
- [Getting started](#getting-started)
- [Tests](#tests)
- [Project layout](#project-layout)
- [Not done yet](#not-done-yet)
- [Known quirks](#known-quirks)

## Status at a glance

| Area | Status |
| --- | --- |
| Learning content (Write, Read, Practice, Test) | ✅ Done |
| Handwriting grading (letters, matras, words) | ✅ Done, with an on-device model |
| English / Hindi app language | ✅ Done |
| Parent Hub (children, homework, challenges, reports) | ✅ Done |
| Firebase (Auth + Firestore), project `hindimitra-4c8f2` | ✅ Connected, rules deployed |
| Parent account with email + verified phone | ✅ Done |
| Automatic full backup and restore | ✅ Done |
| Child device pairing by code | ✅ Done |
| Real billing (subscriptions) | ⏳ Local mock only |
| Crash reporting / analytics | ⏳ Console logging only |

## What has been built so far

A summary of every stage of the project, oldest first (dates are commit dates, 2026).

### 1. First version — 23 Oct

- Flutter port of *Hindi Sikho*: five tabs (Home · Learn · Practice · Test · Upcoming), all writing and reading
  activities, rewards, badges, leaderboard, settings with nine themes, all original JSON content and audio clips.

### 2. Intro, profile menu, better grading, vocabulary, read-along — 4 Nov ([PR #1](https://github.com/VOX-Software-LLC/HindiMitra/pull/1))

- **Intro screen** with the tricolour, Ashoka Chakra, "Made in India" and the developer credit.
- **Profile drop-down** on Home (score, profile, rewards, leaderboard, switch learner, parent zone, settings,
  help), a streak chip and a weekly streak card.
- **Letters:** hand-drawn tracing guides and corrected stroke order for ग, न, भ, द, छ, क्ष, ज्ञ (छ now 4 strokes).
- **Word grading anywhere on the pad:** straightens tilted writing, tells the header line from matra tops, and
  grades the header and the letters separately.
- **Letter grading** straightens tilted letters; on Android/iOS the on-device handwriting recogniser confirms
  words and letters.
- **Vocabulary:** topic grid, flip flash cards and a word-card grid.
- **Story reading:** natural speed scale (default Slow, remembered) and a read-along player with word-by-word
  highlighting, repeat and hide-English.

### 3. Sync with the released APK — 29 Nov

- Source matched exactly to the `HindiMitra.apk` build of 29 Nov.
- **English / Hindi UI strings** in `assets/i18n/` with a loader (`lib/l10n.dart`).
- **On-device letter-shape model** (TensorFlow Lite) with its training tools in `tool/shape_model/`.
- Letter example cards and a voice speed picker.
- Updates across learn, reading, writing, Parent Hub and account screens.
- New tests: listening layout, rough pad, shape model, strings.

### 4. Firebase backend — 1 Dec ([PR #2](https://github.com/VOX-Software-LLC/HindiMitra/pull/2))

- Connected to Firebase project **`hindimitra-4c8f2`**: `firebase_options.dart`, `google-services.json`,
  Google Services Gradle plugin, `.firebaserc`; Firestore rules and indexes deployed.
- Streaks, daily logs and charts use **local calendar days** (`lib/data/day_keys.dart`) instead of UTC.
- A forgotten **parent PIN can be reset offline** with a grown-up check.
- "Join with a code" appears only when the cloud is connected.
- More Parent Hub labels translated; Hindi strings added.
- `kotlin.incremental=false` fixes the Android build when the project and Flutter SDK are on different drives.

### 5. Parent account with email + phone, full automatic backup — 1 Dec ([PR #3](https://github.com/VOX-Software-LLC/HindiMitra/pull/3))

- **Sign-in gate after the intro** (`lib/screens/accounts/account_gate.dart`): create an account with email and
  password, or sign in by email, mobile (SMS) or Google; then **verify a mobile number by SMS**, linked to the
  same Firebase user. A phone-first sign-in adds an email.
- Then the device is set up: **restore the account's backup**, keep this device's data, or create the parent
  profile.
- A child's own device can still **join with a parent's pairing code**.
- **BackupService:** everything on the device (learners, parents, homework, challenges, settings and every
  learner's progress) is backed up to `parents/{uid}/backup` in parts, about 20 s after a change (at most 2 min
  while busy), and restored on sign-in on a new device.
- Signing out keeps the parent linked to the account and backs up first.
- Firestore rules: backup documents are readable/writable only by the account owner, with a phone number or an email.
- Auth emulator moved to port 9199 (9099 sits in a Windows reserved port range).

### 6. Documentation — 2 Dec

- This README rewritten to describe the whole project as it stands.
- `android/.kotlin/` (Kotlin build cache) added to `.gitignore`.

## Features

- **Write:** letter canvas with 4 stages and stroke grading, matra course and quiz, word writing, rough pad,
  speed challenge, dictation, letter comparison, random drill, conjunct practice.
- **Read:** flashcards, matching quiz, word reading, sentence building, story reading with read-along,
  pronunciation coach (on-device speech recognition), picture match, word builder, fill in the blank, Hindi
  numbers, letter sound quiz, letter pairs, word speed reading, rhyming words, odd one out, dialogue reading,
  vocabulary categories.
- **Dictionary:** an offline English ⇄ Hindi translator built from the lesson data and a hand-checked lexicon,
  keeping every meaning (e.g. "water" → पानी and जल).
- **Progress:** daily-goal ring, streaks, stars and points, 14 badges with reveal animation and confetti,
  leaderboard.
- **Parent Hub:** children, per-child and per-skill analytics, homework (assignments), challenges,
  achievements, weekly summary, reports with practice-time and accuracy charts, PIN-protected.
- **Personalisation:** nine themes (Sunny Day, Starry Night, Tiranga, Web Hero, Night Guardian, Ocean, Jungle,
  Space, Candy), English or Hindi app language, the learner's name in Hindi with a correctable spelling, male or
  female voice and voice speed.
- **Extras:** reminders and streak alerts, Help & FAQ, paywall UI, contact sales.
- **Offline-first:** fonts, audio (male and female clips) and all content are bundled; the app works fully
  without a connection, and the cloud is used for accounts, sync and backup.

## How the app flows

```
Intro ─► Account gate (sign in / create account, verify phone)
            │
            ├─ restore backup / keep device data / create parent profile
            │
            ▼
       "Who's using HindiMitra?"  (persona screen)
            ├─ learner avatar ─► learner app (Home · Learn · Practice · Test · Upcoming)
            └─ parent + PIN   ─► Parent Hub
```

A child's own device can skip the account gate by joining with a pairing code from the parent.

## Accounts, cloud and backup

| Piece | Where |
| --- | --- |
| Firebase connection, online/offline detection | `lib/services/cloud.dart` |
| Parent accounts (email, Google, SMS, phone linking) | `lib/services/cloud_accounts.dart` |
| Sign-in gate and device setup | `lib/screens/accounts/account_gate.dart` |
| Child-device pairing | `lib/screens/accounts/pairing_screens.dart` |
| Live sync of learners' records | `lib/services/sync_service.dart`, `lib/services/record_merge.dart` |
| Full backup / restore | `lib/services/backup_service.dart` |
| Security rules / indexes | `firestore.rules`, `firestore.indexes.json` |

Firestore lives in **asia-south1 (Mumbai)**. To point the app at a different Firebase project:

```bash
firebase login
flutterfire configure --project=<your-project-id> --platforms=android,ios,web
firebase use <your-project-id>
firebase deploy --only firestore:rules,firestore:indexes
```

### Local emulators

To try sign-in and backup without touching the real project:

```bash
firebase emulators:start --project demo-hindimitra --only auth,firestore
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true
```

Auth runs on port 9199, Firestore on 8080, and the Emulator UI on http://127.0.0.1:4000. The emulators enforce
`firestore.rules`. The `flutter-web-emulator` entry in `.claude/launch.json` runs the second step.

## Handwriting grading

- `lib/services/stroke_evaluator.dart` grades letters stroke by stroke against `assets/data/stroke_templates.json`
  and straightens tilted letters by their header / standing line.
- `lib/services/word_grader.dart` grades words written anywhere on the pad, levelling the line and separating
  the header from matra tops.
- `lib/services/matra_checker.dart` grades only the matra sign in the matra course.
- `lib/services/shape_model.dart` runs a small TensorFlow Lite model (`assets/models/`) that scores how close a
  drawing is to the target letter. It is trained by `tool/shape_model/train.py` on handwriting generated from
  the app's own letter templates (`tool/shape_model/gen.py`).
- `lib/services/ink_recognizer.dart` uses ML Kit Digital Ink on Android/iOS to confirm words and letters.

## Getting started

Requires Flutter 3.22+ (Dart 3.4+).

```bash
flutter pub get
flutter run                    # device / emulator
flutter run -d chrome          # web
```

### Android build

```bash
flutter build apk --release
```

`android/gradle.properties` sets moderate Gradle/Kotlin memory limits and `kotlin.incremental=false`, which is
needed when the project and the Flutter SDK are on different drives (e.g. project on `F:`, Flutter on `C:`).
`flutter_local_notifications` needs core library desugaring and the permissions in `AndroidManifest.xml`
(already set up).

### Web

`flutter run -d web-server` needs the Dart Debug Chrome extension, so for a quick local run build and serve:

```bash
flutter build web --release
python -m http.server 8765 --directory build/web --bind 127.0.0.1   # open http://127.0.0.1:8765
```

Hard-refresh (Ctrl+Shift+R) after rebuilding. The release output in `build/web` is ready for Cloudflare Pages
(`_headers` and `_redirects` are in `web/`).

### App icon

The icon is `assets/images/icon.png` (adaptive foreground: `assets/images/adaptive-icon.png`). After replacing
it, regenerate the platform icons with `dart run flutter_launcher_icons`.

### Fonts

Baloo 2, Nunito and Tiro Devanagari Hindi are bundled in `assets/google_fonts/` and preloaded before the first
frame, so the app works offline and text never jumps from a fallback font.

## Tests

```bash
flutter test
```

24 test files in `test/` cover stroke grading, word writing anywhere on the pad, the shape model, the matra
course, grading feedback, accounts, record merging, translation and transliteration, UI strings, content QA,
and layout: `layout_overflow_test.dart` opens every screen at 320×568, 360×690 and 412×915 with a 1.2× font and
fails on any overflow; `layout_wide_test.dart` does the same at 800×900 and 1280×900.

## Project layout

```
lib/
  main.dart              app + theme switching
  app_session.dart       who is using the app (learner / parent)
  l10n.dart              English / Hindi strings
  routes.dart            route-name → screen registry
  firebase_options.dart  Firebase keys (generated by flutterfire)
  theme/                 palette, themes, fonts, toy shadows
  store/app_store.dart   app state, saved locally (shared_preferences)
  data/                  models, lessons, word bank, lexicon, matra course, parent hub figures, day keys
  services/              cloud, accounts, sync, backup, speech, grading, shape model, notifications, billing
  widgets/               toy buttons, canvases, quiz widgets, profile menu, badges …
  screens/               intro, persona, home, learn, practice, test, settings, help, paywall …
  screens/accounts/      sign-in gate, parent setup, PIN pad, pairing, homework
  screens/parent/        Parent Hub tabs and analytics
  screens/matra/         matra course
  screens/writing/       Write-tab activities
  screens/reading/       Read-tab activities
assets/                  data/*.json, i18n/*.json, models/, audio/ (male + female), images, fonts
tool/                    stroke template source, shape-model data generation and training
test/                    unit, widget and layout tests
web/                     index.html, manifest, icons, Cloudflare _headers/_redirects
docs/                    README image, screenshots, QA notes
firestore.rules          Firestore security rules
```

## Not done yet

- **Real billing** (RevenueCat / Stripe): the paywall UI is complete, but "Start subscription" uses a local mock
  that sets `isPremium = true`.
- **Crash reporting and analytics:** `lib/services/crash_reporter.dart` logs to the console; Crashlytics or
  Sentry can be plugged in there.
- **Teacher / school flow** (dashboard, students, school codes) from the original app.
- Contact sales opens a pre-filled e-mail instead of calling a backend.
- More app languages (listed as "coming soon" in Settings).

## Known quirks

Kept to match the original app:

- Fill-in-the-blank reports the *previous* score on the final result.
- The Hindi Numbers quiz re-shuffles its options on every state change and cannot advance past question 10.
- Sentence Build shuffles its tiles once per sentence.
- The Parent Dashboard premium-gate "Upgrade to Premium" button has no action.

## Naming

The Dart package is `hindi_mitra` and the Android/iOS bundle id is `com.hindimitra.app`. Progress is saved under
the storage key `hindi-mitra-store`; data saved under the old key `hindi-sikho-store` is still read on first
launch so it carries over.
