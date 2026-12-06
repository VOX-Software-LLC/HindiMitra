# HindiMitra — Feature Tree

Every feature in the app, laid out as a tree and then described the way it actually behaves today. The
descriptions come from the source code (the file for each feature is linked), not from plans.

Legend: ✅ working · 🧪 works with mock or local data only · 🔜 planned (shown on the Upcoming tab)

```
HindiMitra
├── 1. Launch & access
│   ├── Intro screen ............................ ✅
│   ├── Account gate (parent sign-in) ........... ✅
│   │   ├── Email + password / Google / mobile SMS
│   │   ├── Phone verification (SMS) linked to the same account
│   │   └── Device setup: restore backup · keep device data · new parent
│   ├── Child device pairing (code) ............. ✅
│   └── "Who's using HindiMitra?" persona screen  ✅
│
├── 2. Learner app (5 tabs)
│   ├── Home .................................... ✅
│   │   ├── Daily goal ring · streak card · homework & challenges
│   │   └── Profile menu → Profile · Rewards · Leaderboard · Switch learner · Parent zone · Settings · Help
│   ├── Learn
│   │   ├── Write course ........................ ✅
│   │   │   ├── Vowels & consonants (4-stage letter canvas)
│   │   │   ├── Matra course (10 levels: See → Write → Use)
│   │   │   ├── Word writing / letter-by-letter writing
│   │   │   └── Conjuncts (क्ष त्र ज्ञ, र-forms, half letters)
│   │   └── Read course (17 activities × up to 10 levels) ✅
│   ├── Practice (free practice, no pass/fail) ... ✅
│   │   ├── Writing: Rough pad · Random drill · Speed challenge · Dictation
│   │   │            Letter comparison · Write my name · Conjuncts
│   │   └── Reading & speaking: Flashcards · Speed reading · Pronunciation coach
│   │                           Word builder · Vocabulary …
│   ├── Test (scored quizzes) .................... ✅
│   │   ├── Letter tests: Letter quiz · Letter sound quiz · Letter pairs · Matra quiz
│   │   └── Word tests: Picture match · Odd one out · Rhyming words · Fill in the blank · Hindi numbers
│   └── Upcoming ................................ 🔜 (+ working Translation preview ✅)
│
├── 3. Handwriting engine
│   ├── Stroke grading (letters) ................ ✅
│   ├── Word grader (write anywhere, tilt-proof)  ✅
│   ├── Matra checker (grades only the sign) .... ✅
│   ├── On-device shape model (TensorFlow Lite) . ✅
│   └── ML Kit ink recognition (Android/iOS) .... ✅
│
├── 4. Motivation
│   ├── Stars, points, streaks, daily goal ...... ✅
│   ├── Badges with unlock animation ............ ✅
│   └── Leaderboard ............................. 🧪 mock data
│
├── 5. Parent Hub (PIN-protected)
│   ├── Home dashboard .......................... ✅
│   ├── Children (add / edit / codes / switch) .. ✅
│   ├── Assignments (homework) .................. ✅
│   ├── Challenges .............................. ✅
│   ├── Reports · Child analytics · Skill analytics · Weekly summary ✅
│   ├── Achievements ............................ ✅
│   ├── Student record + shareable report ....... ✅
│   └── Settings (account, backup, link child, lock) ✅
│
├── 6. Cloud (Firebase)
│   ├── Accounts (Auth) ......................... ✅
│   ├── Live sync of learners' records .......... ✅
│   ├── Full automatic backup & restore ......... ✅
│   └── Firestore security rules ................ ✅
│
├── 7. Personalisation & settings
│   ├── 9 themes · English/Hindi UI · Hindi name spelling ✅
│   ├── Voice (male/female) and speed ........... ✅
│   └── Reminders & streak alerts ............... ✅
│
└── 8. Extras
    ├── Offline dictionary (English ⇄ Hindi) .... ✅
    ├── Help & FAQ .............................. ✅
    ├── Paywall ................................. 🧪 local mock billing
    └── Contact sales ........................... 🧪 opens a pre-filled e-mail
```

---

## 1. Launch & access

**Intro screen** — [`intro_screen.dart`](../lib/screens/intro_screen.dart)
Shown on every launch: a turning Ashoka Chakra with Hindi letters drifting around it, the HindiMitra wordmark, a
drawn Indian flag, "Made in India" and "Developed by Vox Software LLC". First-time users tap to begin; returning
users are moved on automatically after a moment (tap anywhere to skip).

**Account gate** — [`accounts/account_gate.dart`](../lib/screens/accounts/account_gate.dart)
The app opens only once a parent account is set up on the device.
- The parent creates an account with email and password, or signs in by email, Google or mobile number (SMS code).
- Email is the main way in. A mobile number (verified by SMS) also works, and either one is enough.
- Device setup: **restore** the account's backup, **keep** what is already on this device, or create a
  **new parent profile**. A parent from another device keeps the same Parent ID and sets a new PIN for this device.
- If Firebase can't start, the app keeps working fully offline.

**Child device pairing** — [`accounts/pairing_screens.dart`](../lib/screens/accounts/pairing_screens.dart),
[`accounts/code_pad.dart`](../lib/screens/accounts/code_pad.dart)
A child's own phone or tablet joins their record with a one-time code from a parent, without needing an
account or password. From then on, progress syncs. The parent's screen shows the code counting down to expiry and
says when it has been used. The same flow invites a second parent. Codes are typed on a phone-keyboard-style
pad; a wrong code shakes red and clears.

**Persona screen** — [`persona_screen.dart`](../lib/screens/persona_screen.dart)
"Who's using HindiMitra?" A learner taps their avatar to open their app. A parent taps theirs and enters a PIN to
open the Parent Hub (or sets up a parent the first time).

**Parent PIN** — [`accounts/pin_pad.dart`](../lib/screens/accounts/pin_pad.dart)
A 6-character code on a lock-screen-style pad. Wrong attempts count towards a lockout. Old 4-digit PINs still work
once, then the parent is asked for a 6-character one. "Stay unlocked" keeps the hub open for a few minutes.
**Forgot PIN:** sign in to the cloud account again, or, offline, pass a grown-up check.

## 2. Learner app

**App shell** — [`app_shell.dart`](../lib/screens/app_shell.dart)
Five tabs: Home · Learn · Practice · Test · Upcoming. Bottom tabs on phones, a top pill bar on wide screens
(≥1024 px). Each tab keeps its own back-stack.

### Home — [`home_screen.dart`](../lib/screens/home_screen.dart)
- **Header:** avatar and name in English and Hindi (tap for the profile menu), Rewards chip, Settings.
- **Daily goal:** a progress ring for today's practice with a nudge to keep going.
- **Streak card:** days in a row, best run, and this week at a glance (🔥 on streak days, ✓ on practice days,
  today ringed). It nudges the child when today still needs practice.
- **Homework & challenges:** what parents have set, with progress and a "Go" button that opens the right
  activity. Hidden when there is none.
- **Profile menu** ([`widgets/profile_menu.dart`](../lib/widgets/profile_menu.dart)): score, Profile, Rewards,
  Leaderboard, Switch learner, Parent zone, Settings, Help.

### Learn → Write — [`writing/writing_menu_screen.dart`](../lib/screens/writing/writing_menu_screen.dart)
Vowels and consonants in an accordion, plus the practice activities.

- **Letter canvas** — [`writing_canvas_screen.dart`](../lib/screens/writing/writing_canvas_screen.dart)
  Four stages per letter. The tracing guide fades after every good write and is gone by write 10, which is
  written from memory (stage 4 gives a small accuracy bonus). A letter is mastered after 3 good writes (2+ stars)
  in each of stages 1–3 and one from memory. Profile difficulty shifts the score (Easy +10, Hard −10), and the
  result card shows exactly how the final accuracy was reached.
- **Matra course** — [`matra/matra_level_screen.dart`](../lib/screens/matra/matra_level_screen.dart),
  [`matra_round.dart`](../lib/screens/matra/matra_round.dart)
  10 levels, each its own game. Every round runs **See** (the sign animates onto the letter, with sound) →
  **Write** (only the sign, in the right spot; early levels light up where it goes) → **Use** (complete a real
  word such as क _ म). Wrong choices are signs children commonly confuse with the right one. Mistakes get a
  friendly placement hint instead of a red ✗, and each level has tips for parents to try at home.
- **Write my name** — [`matra/name_card_screen.dart`](../lib/screens/matra/name_card_screen.dart)
  The child traces their own name in Devanagari (graded by the word grader) and gets a name card they can share.
- **Word writing** — [`word_writing_screen.dart`](../lib/screens/writing/word_writing_screen.dart)
  *Word Writing:* the whole word on one ruled line, graded block by block, including whether the header line
  (शिरोरेखा) runs across the word. It is repeated an adaptive number of times. *Letter Writing:* one block at a
  time with an animated stroke-order guide. On Android/iOS the handwriting recogniser also checks it reads as the
  right word.
- **Conjuncts** — [`conjunct_practice_screen.dart`](../lib/screens/writing/conjunct_practice_screen.dart)
  Shows how a joined letter is built (first letter + halant + second letter = result), colour-coded, with its
  own stroke guide for क्ष त्र ज्ञ, र-forms and half-letter forms.

### Learn → Read — [`reading/reading_menu_screen.dart`](../lib/screens/reading/reading_menu_screen.dart)
17 activities, most with 10 levels. Each card shows stars per level and opens the next level straight away.

| Activity | What it really does |
| --- | --- |
| [Flashcards](../lib/screens/reading/flashcards_screen.dart) | One study card at a time: letter, sound, example word. Swipe or Back/Next (wraps around), Listen plays the letter and example. 4 sections incl. joined letters. |
| [Letter Quiz](../lib/screens/reading/matching_quiz_screen.dart) | Each level has its own rules: see the letter and pick the sound, hear it and pick the letter, read romanised sound and pick, or pick the letter a picture starts with. Look-alike wrong answers, timers, lives or streak goals on harder levels. |
| [Letter Pairs](../lib/screens/reading/letter_pairs_quiz_screen.dart) | Hear one of two (or three) sound-alike letters, played slowed down, and pick it. |
| [Letter Sound Quiz](../lib/screens/reading/letter_sound_quiz_screen.dart) | Hear each option, then pick the right sound. |
| [Word Reading](../lib/screens/reading/word_reading_screen.dart) | Tap syllables to hear them, play the full word, reveal the meaning. |
| [Speed Reading](../lib/screens/reading/word_speed_reading_screen.dart) | A Hindi word flashes briefly; pick its meaning. |
| [Rhyming Words](../lib/screens/reading/rhyming_words_screen.dart) | Find which words rhyme. |
| [Odd One Out](../lib/screens/reading/odd_one_out_screen.dart) | Pick the word that doesn't belong. Easy levels use far-apart groups, hard levels near ones (fruit vs vegetable); a sound mode groups by first letter. No word repeats in a session. |
| [Dialogue Reading](../lib/screens/reading/dialogue_reading_screen.dart) | Read short conversations line by line. |
| [Vocabulary](../lib/screens/reading/vocab_category_screen.dart) | Topic grid, flip flash cards and a word-card grid. |
| [Sentence Building](../lib/screens/reading/sentence_build_screen.dart) | Put scrambled word tiles in order. |
| [Story Reading](../lib/screens/reading/story_reading_screen.dart) | Tap words for meanings, play sentences, quiz at the end. Read-along player highlights each sentence or word and scrolls to it, with a remembered speed (default Slow), repeat and hide-English. |
| [Pronunciation Coach](../lib/screens/reading/pronunciation_coach_screen.dart) | Say the word; the phone's on-device speech recognition scores it (no internet, no API key). |
| [Picture Match](../lib/screens/reading/picture_match_screen.dart) | Match a Hindi word to its picture. |
| [Word Builder](../lib/screens/reading/word_builder_screen.dart) | Assemble syllables into the word. |
| [Fill in the Blank](../lib/screens/reading/fill_blank_screen.dart) | Pick the word that completes the sentence. |
| [Hindi Numbers](../lib/screens/reading/numbers_screen.dart) | Numerals ० to २० with a 1–10 quiz. |

### Practice — [`practice_screen.dart`](../lib/screens/practice_screen.dart)
Free practice grouped by skill, with no pass or fail.
- **Rough pad** ([`rough_pad_screen.dart`](../lib/screens/writing/rough_pad_screen.dart)): a scratch book where nothing is
  graded or recorded. A tall copybook page that zooms 50–400 % and pans. Pen, highlighter, eraser (also the
  stylus's eraser end), lasso select (move, recolour, resize, duplicate, delete), hand tool, undo/redo. Palm
  rejection once a stylus is used. A stroke-order guide for the model word sits in an empty spot and moves to a
  fresh spot after each try.
- **Random drill** ([`random_drill_screen.dart`](../lib/screens/writing/random_drill_screen.dart)): letters dealt like
  cards, every letter once before repeats and never the same twice in a row. A "weakest" mode uses the 8 letters
  with the lowest accuracy.
- **Speed challenge** ([`speed_challenge_screen.dart`](../lib/screens/writing/speed_challenge_screen.dart)): write as many
  letters as you can, with a quick verdict flashed after each.
- **Dictation** ([`dictation_screen.dart`](../lib/screens/writing/dictation_screen.dart)): hear a letter at your voice
  speed, write it. If it looks like a different letter, it tells you which.
- **Letter comparison** ([`letter_comparison_screen.dart`](../lib/screens/writing/letter_comparison_screen.dart)): how two
  look-alike letters differ, as a one-line rule plus a feature-by-feature table.
- Plus Write my name, Conjuncts, Flashcards, Speed reading, Pronunciation coach, Word builder and Vocabulary.

### Test — [`test_screen.dart`](../lib/screens/test_screen.dart)
Scored quizzes to check what has been learned.
- **Letter tests:** Letter quiz · Letter sound quiz · Letter pairs · Matra quiz (pick the right vowel sign).
- **Word tests:** Picture match · Odd one out · Rhyming words · Fill in the blank · Hindi numbers.

### Upcoming — [`upcoming_screen.dart`](../lib/screens/upcoming_screen.dart)
What's planned next and why, each with a "Remind me" toggle: Translation, learn from your own language (Marathi,
Bengali …), smart AI handwriting check, speak & score, story library with audio, classes & teachers, family
accounts, certificates. **Translation** already has a working preview ([`translation_screen.dart`](../lib/screens/translation_screen.dart)):
an offline English ⇄ Hindi dictionary built from the lesson words and a hand-checked lexicon that keeps every
meaning ("water" → पानी, जल; "कल" → yesterday, tomorrow).

## 3. Handwriting engine

| Part | File | What it does |
| --- | --- | --- |
| Stroke grading | [`stroke_evaluator.dart`](../lib/services/stroke_evaluator.dart) | Compares each stroke with the letter's template (`assets/data/stroke_templates.json`); straightens tilted letters using the header and standing line. |
| Word grader | [`word_grader.dart`](../lib/services/word_grader.dart) | Grades words written anywhere on the pad: levels slanted writing, tells the header line apart from matra tops, scores the header and each block separately. |
| Matra checker | [`matra_checker.dart`](../lib/services/matra_checker.dart) | In the matra course, grades only the sign and where it was placed. |
| Shape model | [`shape_model.dart`](../lib/services/shape_model.dart) | A small TensorFlow Lite model (`assets/models/`) scores whether the drawing is the target letter, plus proportions, line placement, missing parts and stray ink. It is trained by `tool/shape_model/` on handwriting generated from the app's own templates. |
| Ink recognition | [`ink_recognizer.dart`](../lib/services/ink_recognizer.dart) | On Android/iOS, Google ML Kit Digital Ink confirms which letter or word was written. |

## 4. Motivation

- **Stars, points, daily goal and streaks** are stored per learner; days use the device's local calendar
  ([`data/day_keys.dart`](../lib/data/day_keys.dart)).
- **Rewards** ([`rewards_screen.dart`](../lib/screens/rewards_screen.dart)): a badge grid with progress per badge,
  category tabs and a detail sheet. An unlock animation with confetti plays the first time a badge is seen.
- **Leaderboard** ([`leaderboard_screen.dart`](../lib/screens/leaderboard_screen.dart)): 🧪 uses sample data, as in
  the original app.

## 5. Parent Hub — [`parent/parent_shell.dart`](../lib/screens/parent/parent_shell.dart)

Opened from the persona screen or the profile menu with the parent's PIN. It has its own tab bar: Home, Children,
Assignments, Reports and Settings.

- **Home** ([`dashboard_tab.dart`](../lib/screens/parent/dashboard_tab.dart)): greeting, child picker, the child's
  banner (class, age, today's status, overall progress ring), headline figures, progress by skill, quick actions,
  open assignments and recent wins.
- **Children** ([`children_tab.dart`](../lib/screens/parent/children_tab.dart)): a card per child (age, class, "practised
  today / last active 3 days ago"); add or edit a child; show, copy or change a child's 6-character login code;
  switch into the child's app; assign work.
- **Assignments** ([`assignments_tab.dart`](../lib/screens/parent/assignments_tab.dart),
  [`assign_activity_screen.dart`](../lib/screens/parent/assign_activity_screen.dart),
  [`assignment_detail_screen.dart`](../lib/screens/parent/assignment_detail_screen.dart)):
  assign in four steps (child → category → set-up → review), with deadline chips or a calendar. The detail page
  shows progress, every attempt (with the child's actual handwriting over a faint model letter), the score trend,
  and a message thread with quick cheers and optional bonus stars. Edit, extend, reassign or delete from the ⋮ menu.
  A quick homework sheet ([`accounts/homework_sheet.dart`](../lib/screens/accounts/homework_sheet.dart)) sets "finish a
  level", "write a letter well N times" or "N writing practices" with a due date and note.
- **Challenges** ([`challenges_screen.dart`](../lib/screens/parent/challenges_screen.dart)): title, child, kind,
  target, time limit, reward and a motivational message (templates fill it in fast). Shows active ones with progress,
  then won and expired ones.
- **Reports** ([`reports_tab.dart`](../lib/screens/parent/reports_tab.dart)): weekly, monthly and all-time practice
  time, activities, writing accuracy, letters and consistency, each compared with the previous period. Practice-time
  and accuracy charts, plus a dot-per-day consistency strip.
- **Child analytics** ([`child_analytics_screen.dart`](../lib/screens/parent/child_analytics_screen.dart)): overall,
  writing and reading progress, letters mastered, daily/weekly activity, achievement history.
- **Skill analytics** ([`skill_analytics_screen.dart`](../lib/screens/parent/skill_analytics_screen.dart)): letter by
  letter and matra by matra accuracy bands, strong and weak letters, automatically found weak areas, and what to
  practise next, each with a one-tap "Assign".
- **Weekly summary** ([`weekly_summary_screen.dart`](../lib/screens/parent/weekly_summary_screen.dart)): an automatic
  report with a headline, wins of the last 7 days, weak areas, and next week's recommended activities (one tap to assign).
- **Achievements** ([`achievements_screen.dart`](../lib/screens/parent/achievements_screen.dart)): badges (earned, in
  reach, locked), milestone tracks for stars, letters and streak, upcoming rewards, and history.
- **Student record** ([`accounts/student_record_screen.dart`](../lib/screens/accounts/student_record_screen.dart)): the
  child's full record (important information, every activity's level, homework) and a **plain-text progress report**
  to share on WhatsApp, by email or with a teacher. Important information (Student ID, birth date, class, school,
  city, emergency contact, linked parents) needs the parent's PIN to edit.
- **Settings** ([`parent_settings_tab.dart`](../lib/screens/parent/parent_settings_tab.dart)): the parent's account,
  cloud backup status (back up now, last backup time, sign out), link a child by Student ID, lock the hub.

## 6. Cloud (Firebase project `hindimitra-4c8f2`, Firestore in Mumbai)

| Feature | File | How it works |
| --- | --- | --- |
| Connection | [`services/cloud.dart`](../lib/services/cloud.dart) | Starts Firebase; if it fails, the app continues offline. Can point at local emulators. |
| Accounts | [`services/cloud_accounts.dart`](../lib/services/cloud_accounts.dart) | Email/password, Google and SMS sign-in; phone and email linked to one user; parent profile at `parents/{uid}`. |
| Live sync | [`services/sync_service.dart`](../lib/services/sync_service.dart), [`record_merge.dart`](../lib/services/record_merge.dart) | While a parent is signed in, each change to a child's progress is merged with the cloud copy, so paired devices stay in step without losing work done on either. |
| Backup | [`services/backup_service.dart`](../lib/services/backup_service.dart) | Everything on the device (learners, parents, homework, challenges, settings, all progress) is saved in parts to `parents/{uid}/backup` about 20 s after a change (at most 2 min when busy). It is restored on sign-in on a new device. Signing out backs up first. |
| Security | [`firestore.rules`](../firestore.rules) | Backup documents can be read and written only by the account owner, and only with a phone number or an email. Child records are created only by parent accounts, never by a child's anonymous device. Rule tests: [`tests/firestore_rules`](../tests/firestore_rules). |

## 7. Personalisation & settings — [`settings_screen.dart`](../lib/screens/settings_screen.dart)

- **9 themes** shown as live previews: Sunny Day, Starry Night, Tiranga, Web Hero, Night Guardian, Ocean, Jungle,
  Space, Candy.
- **App language:** English or Hindi (other languages marked "coming soon").
- **Name:** English name, editable, plus its automatic Hindi spelling with an ⓘ to correct it.
- **Voice:** male or female recorded clips, with a speed picker
  ([`widgets/voice_speed_picker.dart`](../lib/widgets/voice_speed_picker.dart)).
- **Reminders and streak alerts** through local notifications
  ([`services/notification_service.dart`](../lib/services/notification_service.dart)).

## 8. Extras

- **Help & FAQ** — [`help_screen.dart`](../lib/screens/help_screen.dart).
- **Paywall** — [`paywall_screen.dart`](../lib/screens/paywall_screen.dart): 🧪 the full plans UI is built, but
  "Start subscription" only turns premium on locally. Real billing (RevenueCat / Stripe) is not connected.
- **Contact sales** — [`contact_sales_screen.dart`](../lib/screens/contact_sales_screen.dart): 🧪 opens your mail app
  with the form pre-filled instead of sending to a backend.
- **Crash safety** — [`services/crash_reporter.dart`](../lib/services/crash_reporter.dart): a broken widget shows a
  friendly "try again" panel instead of a grey box. Errors are logged to the console only (no Crashlytics/Sentry yet).
