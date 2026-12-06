# QA report: HindiMitra

**Date:** 6 December 2026
**Branch:** `feature/email-sign-in-and-backups` (PR #7)
**Scope:** automated tests, static analysis, Firestore rule tests, release builds, security review, dependency audit. Device testing was **not** run (no phone or emulator was connected to the test machine).

## Summary

| Area | Result |
|---|---|
| Unit and widget tests | 412 pass, 3 fail (all 3 were failing before this work) |
| Firestore rule tests | 9 of 9 pass (local emulator). Two rule fixes found today are deployed (see below) |
| Static analysis (`flutter analyze`) | No issues, except the missing `assets/models/` folder |
| Release app bundle (`.aab`) | Builds (103.6 MB). Signed with the **debug** key: not accepted by Play |
| Release APK | Builds. Test-number sign-in is off, so testers need real SMS codes |
| Security review (code scan) | No hardcoded secrets, no plain HTTP, no WebView, one exported activity |
| Dependency audit | Production packages: 0 known vulnerabilities. Test tooling: 12 (not shipped) |
| Device testing | **Not run.** See the checklist in [PLAY_STORE_READINESS.md](PLAY_STORE_READINESS.md) |

**Verdict:** ready for internal testing on real phones. **Not ready for the Play Store** until the P0 items below are closed.

## What worked well

- **412 automated tests pass**, covering accounts and PIN lockout, parent hub, stroke grading, layouts, content checks, and strings.
- **Old 4-digit PINs still open** and move to the stronger hash (new test covers this).
- **Firestore rules block what they should:** a backup from an account with no email or phone, another parent's backup, a child's anonymous device creating a child record, a paired child device changing who a child belongs to, and freeing a Parent ID you don't hold. Each is covered by a test that passes against the emulator.
- **Analysis is clean** for all app code.
- **Release bundle and APK build** without errors from our code.

## Found and fixed during this pass

| Priority | Finding | Fix | Status |
|---|---|---|---|
| **P0** | **A paired child device's progress never reached the cloud.** Its sync writes progress and the child's summary in one batch. The rules allowed the progress write but rejected the summary write, and Firestore rejects a whole batch if any part fails. A child's lesson progress would therefore not appear on the parent's phone. Found with a probe on the emulator (`PERMISSION_DENIED`). | Rules: a paired device may update only `summary` and `updatedAt` on the child's record. It still cannot change owners, parents or devices. Two regression tests. | **Fixed and deployed** to `hindimitra-4c8f2`. Needs a two-phone check (P0 device test) |
| P1 | Anonymous child devices could create child records | Rule: only a non-anonymous parent can create a child record. The app never creates one from a child device (checked the sync and pairing code). | **Fixed and deployed** |
| P1 | A Parent ID could not be freed when an account was deleted | Rule: the holder of the ID can delete its claim | **Fixed and deployed** |

## Where it fails

| # | Priority | Area | What happens | Evidence | Owner |
|---|---|---|---|---|---|
| 1 | **P0** | Signing | Release bundle uses the debug key. Play rejects it. | [android/app/build.gradle.kts](../android/app/build.gradle.kts): falls back to debug when `key.properties` is missing | You: create the upload key |
| 2 | **P0** | Legal | No privacy policy URL, so the full-policy link is hidden. Play requires one. | `kPrivacyPolicyUrl` is empty in [lib/data/legal.dart](../lib/data/legal.dart) | You: publish the policy |
| 3 | **P0** | Legal | No web link for account deletion. Play requires one as well as the in-app option. | Not built | You: provide a URL or email |
| 4 | **P0** | Testing | No device test has been run. Sign-in by SMS, voices, stroke grading, pairing, and offline sync are unverified on a phone. | Checklist in [PLAY_STORE_READINESS.md](PLAY_STORE_READINESS.md) | You or a tester, on a real phone |
| 5 | **P1** | Scoring | A neatly written **मोर** scored **51** (expected 80 or more). A correct child's writing can be marked wrong. | `write_anywhere_test.dart:96`: "every practice word scores well however a child writes it" | Dev: investigate the grader |
| 6 | **P1** | Shape grading | The letter-shape model file is not in the repo, so shape grading is off in every build. | `shape_model_test.dart`: "the model file ships with the app and is small" | You: send the file, or ask me to retrain |
| 7 | **P1** | Shape tests | A fixture the test needs (`test/fixtures/shape_model_render.json`) is not in the repo. | `shape_model_test.dart:12`: file not found | Dev: restore or regenerate the fixture |
| 8 | **P1** | Monitoring | Crashes are only written to the console, so production crashes are invisible after launch. | [lib/services/crash_reporter.dart](../lib/services/crash_reporter.dart) | You: decide on Crashlytics |
| 9 | **P1** | Audio | Two clips (`letter_v01`, `letter_v05`) are marked as failing QA and have not been re-recorded. | [lib/data/audio_qa.dart](../lib/data/audio_qa.dart) | Dev: re-record, then re-check |
| 10 | **P1** | Features | Parent screen tabs (Home, Homework, Reports) and the welcome tour are not built. | Left out to avoid changing screens that already work | Decision needed |

## Not tested yet (gaps in coverage)

These were changed today but have **no automated test**. Treat them as untested until the device checklist passes:

- **Delete account and data** (`CloudAccounts.deleteAccount` and the device wipe). It has no test, and the emulator run covers the rules only, not the function.
- **Email sign-up and sign-in screen** (`account_gate.dart`). Only the code paths are tested by analysis; the screen has no widget test.
- **Backups for email-only accounts** end to end (the rule is tested; the upload is not).
- **App Check activation** at runtime (code added; not enforced; no test).
- **PIN upgrade time on a low-end phone.** PBKDF2 with 10,000 rounds has not been timed on a device. If it takes more than about a second, it will need tuning.
- **Startup on a real device** of the release build (R8 is off, as before).
- **Hindi screens** beyond the strings file; no layout test runs in Hindi.
- **Offline sync and merging** between two devices.
- **Child progress reaching a parent's phone** end to end. The rule fix is tested on the emulator, but the app's sync has not been run against the live project from a real child device.

## Security findings

| # | Priority | Finding | Status |
|---|---|---|---|
| S1 | P0 | Test APK skipped app verification on the live project | **Fixed:** test numbers are debug-only |
| S2 | High | Parent PIN checksum was easy to brute-force from a copy of the backup | **Partly fixed:** PBKDF2 (10,000 rounds) replaces the old checksum for new PINs. Residual risk: a 6-digit PIN has only a million possibilities, and 10,000 rounds is a light cost, so someone with a copy of the backup could try them all in minutes on one graphics card. Raising the rounds (OWASP suggests 600,000 for PBKDF2-SHA256) needs timing on real phones first. Keeping the PIN off the cloud would change the flow, so it was not made |
| S3 | High | No way to delete an account or its data | **Fixed** (untested end to end, see gaps) |
| S4 | Medium | No App Check | **Code added;** enforcement needs the Firebase console and the new app installed everywhere |
| S5 | Medium | No privacy notice for children's data | **Notice added;** policy URL still needed |
| S6 | Medium | Anonymous devices could create child records | **Fixed** (rule + test) |
| S7 | Medium | Parent IDs could not be freed | **Fixed** (rule + test) |
| S8 | Medium | Android backup on by default | **Fixed** (`allowBackup="false"`) |
| S9 | Low | Release build not shrunk or obfuscated | **Open:** R8 crashed on a real phone before; needs device testing |
| S10 | Low | Any signed-in account can read whether a child ID exists, and check a Parent ID's owner | **Accepted:** the app's ID check needs it; changing it would change working flows |
| S11 | Low | Account ID check character misses some typos | **Accepted:** changing it would invalidate IDs already issued |
| S12 | Low | Error text is printed to the console, and could include personal details | **Open:** remove details from error text |
| S13 | Info | Unverified email accounts can back up | **Accepted by you:** each backup is limited to its owner |
| S14 | Info | 12 vulnerabilities in test tooling (npm dev dependencies) | Not shipped in the app. Update when convenient |

## Build and tooling notes

- Several Flutter plugins say they need a newer Kotlin setup ("Built-in Kotlin"). This is a warning now and will block a future Android Gradle Plugin upgrade. Plan the upgrade before then.
- The `assets/models/` folder is missing, so the build prints an error line. The build still completes.
- Target SDK is 36, which meets Play's current requirement.

## Priority order for the next work

1. P0 items 1–4 (signing, privacy policy, deletion link, device test). The device test must include a child's lesson reaching the parent's phone, since that path was broken until today.
2. Investigate the neat-writing score (item 5). It affects children directly.
3. Test the account deletion and sign-in flows on a phone, then add tests for the deletion function.
4. Decide on crash reporting, the shape model, and the two audio clips.
5. Enable R8 only after the device checklist passes.
