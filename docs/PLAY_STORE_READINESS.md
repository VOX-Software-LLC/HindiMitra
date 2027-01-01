# Play Store readiness

What has been checked and fixed in code, what still needs a person (accounts, consoles, a phone), and the test checklist to run on a real device before release.

## Fixed in code

| Area | Change |
|---|---|
| Parent PIN | New PINs use PBKDF2-HMAC-SHA256 (10,000 rounds, per-parent salt). Old PINs still open and are upgraded on their next check. |
| Test phone numbers | Only in debug builds now. Release builds never turn off app verification on the live project. |
| Deleting an account | Parent Hub → "Delete account and data": removes the cloud backup, profile, Parent ID claims and the children only that parent is linked to, then the sign-in, then clears the device. |
| Privacy notice | Shown from the sign-in screen and Parent Hub. Link to the full policy appears once `kPrivacyPolicyUrl` is set in [lib/data/legal.dart](../lib/data/legal.dart). |
| App Check | Code added (Play Integrity in release, debug provider in debug). Not enforced yet; see the console steps below. |
| Firestore rules | Child records can be created only by a parent account (not an anonymous child device). A Parent ID can be freed only by the account holding it. Backups: owner only, with a phone number or an email. A paired child device can save its progress and the child's summary in one batch; before this fix the rules rejected the whole batch, so child progress did not reach parents. |
| Android backup | `allowBackup="false"`, so app data cannot be pulled through Android backup. |
| Release signing | Uses `android/key.properties` when present (see below). Without it, release builds use the debug key, which Play rejects. |
| Strings | Hindi strings added for the matra quiz; unused English keys removed. |

## Testing done

- `flutter analyze`: no issues, except the missing `assets/models/` folder (pre-existing).
- Full test suite: 412 passing, 3 failing. All 3 were already failing before this pass: 2 in `shape_model_test` (the model file is not in the repo) and 1 in `write_anywhere_test`.
- Firestore rule tests (9, on the local emulator): [tests/firestore_rules](../tests/firestore_rules). Run one file at a time (`node --test --test-concurrency=1`); running them in parallel caused an emulator lock timeout.
- Dependency audit: production packages have no known vulnerabilities. The 12 findings in the test tooling (`npm audit`) are development-only and are not in the app.
- Scans: no hardcoded secrets, no plain HTTP, no WebView, one exported activity (the launcher), no debug-only screens reachable in release.

## Needed from you (I cannot do these here)

1. **Upload key.** Create it once and keep it safe; never commit it:
   ```powershell
   keytool -genkey -v -keystore C:\Users\Abhis\hindimitra-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   Then create `android/key.properties` with `storePassword`, `keyPassword`, `keyAlias=upload` and `storeFile=C:/Users/Abhis/hindimitra-upload.jks`. Losing this key means a support request to Google to reset it.
2. **Privacy policy on a public URL**, then give it to me to put in `kPrivacyPolicyUrl`. Play requires it.
3. **Account deletion web page or email address.** Play requires a web link for deletion in addition to the in-app option.
4. **Firebase console:**
   - App Check: register the Android app with Play Integrity, then enforce it for Firestore and Authentication only after the new APK is installed everywhere (otherwise old installs break).
   - Turn on email enumeration protection under Authentication settings.
5. **Google Cloud console:** restrict the Android API key in `lib/firebase_options.dart` to package `com.hindimitra.app` and the signing certificate's SHA-256.
6. **Play Console:** Data safety form, content rating, target audience (a children's app falls under the Families policy, which is stricter), store listing in English and Hindi, icon, screenshots.
7. **Decide on crash reporting.** Crashes currently only go to the console, so production crashes are invisible. Firebase Crashlytics would fix that, but it adds a data type to disclose in the Data safety form.
8. **Letter-shape model.** `assets/models/letter_shape.tflite` is not in the repo. Without it, shape grading is off and the shape tests fail. Send the file, or tell me to retrain it.
9. **A real phone for testing.** Nothing is connected here, so the checklist below has to be run on a device. Send me the results.

## Device checklist (before the release build goes to Play)

Install `HindiMitra-test.apk` on an Android 10+ phone with internet and microphone access.

- Fresh install, create an account with email: it should go straight to setup, with no SMS step.
- Phone sign-in is hidden for the free release (`kPhoneSignInEnabled = false` in [lib/services/cloud_accounts.dart](../lib/services/cloud_accounts.dart)), so skip the SMS checks. The optional phone field in Parent Setup still exists.
- Set a 6-character parent PIN, lock Parent Hub, unlock it, enter a wrong PIN several times (it should lock for longer each time), restart the app, and unlock again.
- Pair a child's device with a code from the parent, then do a lesson on the child's device. Progress should appear on the parent side.
- After changes, check that the backup runs (Firestore console → `parents/{uid}/backup`).
- Parent Hub → "Delete account and data": confirm, then check that the sign-in is gone and this device is cleared.
- Open the privacy notice from the sign-in screen and from Parent Hub.
- Letters, matras, writing, and the matra quiz: check voices and stroke grading by ear and by eye.
- The microphone permission should be asked only when pronunciation is used.
- Airplane mode: lessons still work, and progress syncs once the connection returns.
- Note anything that looks wrong and send screenshots.

## Left for later

- R8 shrinking (`isMinifyEnabled`): off, because a shrunk build crashed on a real phone earlier. Turn it on only after the checklist passes on a device, with the keep rules tested.
- Parent screen tabs (Home, Homework, Reports) and the welcome tour: not built, because they would change screens that already work.
- The two audio clips that failed QA (`letter_v01`, `letter_v05`) still need re-recording.
- The account ID check character misses some single-character typos. Changing it would invalidate IDs already issued.
