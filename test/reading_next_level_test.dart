import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/level_content.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/data/reading_data.dart';
import 'package:hindi_mitra/l10n.dart';
import 'package:hindi_mitra/routes.dart';
import 'package:hindi_mitra/screens/reading/flashcards_screen.dart';
import 'package:hindi_mitra/screens/reading/pronunciation_coach_screen.dart';
import 'package:hindi_mitra/screens/reading/vocab_category_screen.dart';
import 'package:hindi_mitra/screens/reading/word_reading_screen.dart';
import 'package:hindi_mitra/services/speech_recognition_service.dart';
import 'package:hindi_mitra/services/speech_service.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';
import 'package:hindi_mitra/widgets/quiz_common.dart';

/// Every reading level opens the level after it, and the result cards offer
/// Next level when there is one.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppData.load();
    await Fonts.preload();
    SpeechService.muted = true; // no audio in tests
  });

  Future<AppStore> freshStore() async {
    SharedPreferences.setMockInitialValues({});
    return AppStore.load();
  }

  /// The params the reading menu gives a level: its ids and number, then its own params.
  Map<String, dynamic> levelParams(String activityId, String levelId) {
    final a = AppData.readingActivities.firstWhere((x) => x.id == activityId);
    final l = a.levels.firstWhere((x) => x.id == levelId);
    return {'levelId': l.id, 'levelName': l.name, 'levelNumber': l.level, 'activityId': a.id, ...l.params};
  }

  Future<void> pumpIn(WidgetTester tester, Widget child, {AppStore? store}) async {
    // A common phone width, and tall enough for a whole quiz question.
    tester.view.physicalSize = const Size(412, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MaterialApp(home: child);
    await tester.pumpWidget(store == null ? app : ChangeNotifierProvider.value(value: store, child: app));
    await tester.pump();
  }

  test('every reading level opens the level after it, and the last has none', () {
    for (final a in AppData.readingActivities) {
      for (int i = 0; i + 1 < a.levels.length; i++) {
        final next = AppData.nextActivityLevel(a.id, a.levels[i].id);
        expect(next, isNotNull, reason: '${a.id} level ${i + 1}');
        expect(next!.screen, a.screen, reason: a.id);
        expect(next.params['levelId'], a.levels[i + 1].id, reason: a.id);
        expect(next.params['levelNumber'], a.levels[i + 1].level, reason: a.id);
        expect(screenRegistry.containsKey(next.screen), isTrue, reason: a.id);
      }
      expect(AppData.nextActivityLevel(a.id, a.levels.last.id), isNull, reason: a.id);
    }
  });

  testWidgets('a result card shows Next level only when there is one, and calls it', (tester) async {
    var nexts = 0;
    await pumpIn(tester, ScreenScaffold(child: PlainQuizResult(
        emoji: '🎉', stars: 3, scoreText: '4 / 4', message: 'Perfect', onRetry: () {}, onDone: () {},
        onNext: () { nexts++; })));
    expect(find.text(t('common.nextLevel')), findsOneWidget);
    await tester.tap(find.text(t('common.nextLevel')));
    await tester.pump(const Duration(milliseconds: 500)); // let the press feedback finish
    expect(nexts, 1);

    await pumpIn(tester, ScreenScaffold(child: SimpleResult(
        emoji: '🎉', title: 'Done', scoreText: '4 / 4', message: 'Perfect', onRetry: () {}, onDone: () {})));
    expect(find.text(t('common.nextLevel')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vocabulary: the quiz result offers Next level, which opens the next level', (tester) async {
    final s = await freshStore();
    await pumpIn(tester,
        VocabCategoryScreen(params: const {'activityId': 'vocabulary', 'levelId': 'vc01', 'levelNumber': 1}),
        store: s);

    final cat = vocabCategoriesData.first as Map;
    final words = (cat['words'] as List).cast<Map>();
    await tester.tap(find.text(cat['name'] as String));
    await tester.pump();
    await tester.ensureVisible(find.text(t('vocabCategory.testWithQuiz')));
    await tester.tap(find.text(t('vocabCategory.testWithQuiz')));
    await tester.pump();

    // The quiz asks the first four words of the topic, in order; answer each correctly.
    for (final w in words.take(4)) {
      await tester.ensureVisible(find.text(w['english'] as String));
      await tester.tap(find.text(w['english'] as String));
      await tester.pump(const Duration(milliseconds: 1300));
    }
    expect(s.activityProgress['vocabulary'], 1);
    expect(find.text(t('common.nextLevel')), findsOneWidget);

    await tester.tap(find.text(t('common.nextLevel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(t('common.nextLevel')), findsNothing);
    expect(find.text(t('vocabCategory.chooseATopic')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('flashcards: reaching the last card passes the level, and Next level opens the next deck', (tester) async {
    final s = await freshStore();
    await pumpIn(tester,
        FlashcardsScreen(params: const {'activityId': 'flashcards', 'levelId': 'fc02', 'levelNumber': 2, 'pool': 'vowels'}),
        store: s);
    // The vowels deck has 13 cards: Next on the first 12 reaches the last one, where it becomes Finish.
    for (int i = 0; i < 12; i++) {
      await tester.tap(find.text(t('common.next')));
      await tester.pump(); // the page animation starts on this frame
      await tester.pump(const Duration(milliseconds: 400));
    }
    // Level 2 is checked by its own record: the in-order mark only moves with level 1.
    bool levelTwoPassed() => AppData.activityLevelState('flashcards', 1, s.activityProgress, s.activityLevelStars).completed;
    expect(levelTwoPassed(), isFalse);
    await tester.tap(find.text(t('common.finish')));
    await tester.pump();
    expect(levelTwoPassed(), isTrue);
    expect(find.text(t('common.nextLevel')), findsOneWidget);

    await tester.tap(find.text(t('common.nextLevel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 / 33', findRichText: true), findsOneWidget); // the consonants deck
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('word reading: reaching the last word passes the level, and Next level opens the next', (tester) async {
    final s = await freshStore();
    await pumpIn(tester,
        WordReadingScreen(params: const {'activityId': 'word-reading', 'levelId': 'wr01', 'levelNumber': 1}),
        store: s);
    // Next Word on every word but the last reaches the last one, where it becomes Finish.
    final words = wordReadingLevels['wr01']!.length;
    for (int i = 0; i < words - 1; i++) {
      await tester.ensureVisible(find.text(t('wordReading.nextWord')));
      await tester.tap(find.text(t('wordReading.nextWord')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(s.activityProgress['word-reading'] ?? 0, 0);
    await tester.ensureVisible(find.text(t('common.finish')));
    await tester.tap(find.text(t('common.finish')));
    await tester.pump();
    expect(s.activityProgress['word-reading'], 1);
    expect(find.text(t('wordReading.wordsComplete')), findsOneWidget);
    expect(find.text(t('common.nextLevel')), findsOneWidget);

    await tester.tap(find.text(t('common.nextLevel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(t('wordReading.wordReading')), findsOneWidget); // the next level's screen
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('flashcards: Try Again on a finished deck starts it over from the first card', (tester) async {
    final s = await freshStore();
    await pumpIn(tester,
        FlashcardsScreen(params: const {'activityId': 'flashcards', 'levelId': 'fc02', 'levelNumber': 2, 'pool': 'vowels'}),
        store: s);
    for (int i = 0; i < 12; i++) {
      await tester.tap(find.text(t('common.next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text(t('common.finish')));
    await tester.pump();
    await tester.tap(find.text(t('common.tryAgain')));
    await tester.pump();
    await tester.pump();
    expect(find.text('1 / 13', findRichText: true), findsOneWidget);
    expect(find.text(t('common.finish')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('word reading: Try Again on a finished level starts it over from the first word', (tester) async {
    final s = await freshStore();
    await pumpIn(tester,
        WordReadingScreen(params: const {'activityId': 'word-reading', 'levelId': 'wr01', 'levelNumber': 1}),
        store: s);
    final words = wordReadingLevels['wr01']!.length;
    for (int i = 0; i < words - 1; i++) {
      await tester.ensureVisible(find.text(t('wordReading.nextWord')));
      await tester.tap(find.text(t('wordReading.nextWord')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.ensureVisible(find.text(t('common.finish')));
    await tester.tap(find.text(t('common.finish')));
    await tester.pump();
    await tester.tap(find.text(t('common.tryAgain')));
    await tester.pump();
    expect(find.text('1 / $words'), findsOneWidget);
    expect(find.text(t('wordReading.nextWord')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('pronunciation: a level passes at an average of 70 or more, and Next level opens the next', (tester) async {
    final saved = PronunciationCoachScreen.scoreAttempt;
    PronunciationCoachScreen.scoreAttempt = ({required String targetHindi}) async => const PronunciationResult(
        recognizedText: 'x', score: 80, similarity: 0.8, confidence: 0.8, timing: 0.8, usedFallbackLocale: false);
    addTearDown(() => PronunciationCoachScreen.scoreAttempt = saved);

    final s = await freshStore();
    await pumpIn(tester,
        PronunciationCoachScreen(params: const {'activityId': 'pronunciation', 'levelId': 'pc01', 'levelNumber': 1}),
        store: s);
    // Every practice item is said once; the last item's Next becomes Finish.
    final items = pronunciationItemsFor('pc01')!.length;
    for (int i = 0; i < items; i++) {
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      final label = i == items - 1 ? t('common.finish') : t('common.next');
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(s.activityProgress['pronunciation'], 1);
    expect(find.text(t('common.nextLevel')), findsOneWidget);

    await tester.tap(find.text(t('common.nextLevel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(t('pronunciationCoach.pronunciationCoach')), findsOneWidget); // the next level's screen
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('word reading: a timed level counts down, and running out of time is not a pass', (tester) async {
    final s = await freshStore();
    await pumpIn(tester, WordReadingScreen(params: levelParams('word-reading', 'wr10')), store: s);
    expect(find.text('120s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 119));
    expect(find.text('1s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(t('matchingQuiz.timeUp')), findsOneWidget);
    expect(find.text(t('wordReading.timeRanOut')), findsOneWidget);
    expect(find.text(t('wordReading.wordsComplete')), findsNothing);
    // Not a pass: the level is not marked complete, and the progress has not moved.
    expect(AppData.activityLevelState('word-reading', 9, s.activityProgress, s.activityLevelStars).completed, isFalse);
    expect(s.activityProgress['word-reading'] ?? 0, 0);

    // Try Again starts the level over, with a full clock.
    await tester.tap(find.text(t('common.tryAgain')));
    await tester.pump();
    expect(find.text('120s'), findsOneWidget);
    expect(find.text('1 / ${wordReadingLevels['wr10']!.length}'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('untimed levels and the free screens show no countdown', (tester) async {
    await pumpIn(tester, WordReadingScreen(params: levelParams('word-reading', 'wr01')));
    expect(find.byIcon(Icons.timer_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpIn(tester, WordReadingScreen());
    expect(find.byIcon(Icons.timer_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpIn(tester, PronunciationCoachScreen(params: levelParams('pronunciation', 'pc01')));
    expect(find.byIcon(Icons.timer_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pumpIn(tester, PronunciationCoachScreen());
    expect(find.byIcon(Icons.timer_rounded), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('word reading: No Hints hides the romanization after a tap, and an ordinary level still shows it', (tester) async {
    await pumpIn(tester, WordReadingScreen(params: levelParams('word-reading', 'wr09')));
    await tester.tap(find.text('स')); // the first syllable of सपेरा
    await tester.pump();
    expect(find.text('स'), findsOneWidget);
    expect(find.text('sa'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpIn(tester, WordReadingScreen(params: levelParams('word-reading', 'wr01')));
    await tester.tap(find.text('न')); // the first syllable of नल
    await tester.pump();
    expect(find.text('na'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('pronunciation: a timed level counts down, and running out of time records no pass', (tester) async {
    final saved = PronunciationCoachScreen.scoreAttempt;
    PronunciationCoachScreen.scoreAttempt = ({required String targetHindi}) async => const PronunciationResult(
        recognizedText: 'x', score: 90, similarity: 0.9, confidence: 0.9, timing: 0.9, usedFallbackLocale: false);
    addTearDown(() => PronunciationCoachScreen.scoreAttempt = saved);

    final s = await freshStore();
    await pumpIn(tester, PronunciationCoachScreen(params: levelParams('pronunciation', 'pc09')), store: s);
    expect(find.text('60s'), findsOneWidget);
    // One good attempt first, so the average is a pass: running out of time must still record nothing.
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Avg: 90%'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(find.text(t('matchingQuiz.timeUp')), findsOneWidget);
    expect(find.text(t('pronunciationCoach.levelNotYet')), findsOneWidget);
    expect(find.text(t('pronunciationCoach.levelPassed')), findsNothing);
    expect(AppData.activityLevelState('pronunciation', 8, s.activityProgress, s.activityLevelStars).completed, isFalse);
    expect(s.activityProgress['pronunciation'] ?? 0, 0);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('pronunciation: a score still coming in after time ran out is not counted in the next run', (tester) async {
    final pending = Completer<PronunciationResult?>();
    final saved = PronunciationCoachScreen.scoreAttempt;
    PronunciationCoachScreen.scoreAttempt = ({required String targetHindi}) => pending.future;
    addTearDown(() => PronunciationCoachScreen.scoreAttempt = saved);

    await pumpIn(tester, PronunciationCoachScreen(params: levelParams('pronunciation', 'pc09')));
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pump();
    await tester.pump(const Duration(seconds: 60)); // time runs out while still listening
    expect(find.text(t('matchingQuiz.timeUp')), findsOneWidget);

    await tester.tap(find.text(t('common.tryAgain')));
    await tester.pump();
    expect(find.text('60s'), findsOneWidget);
    // The old attempt's score arrives after the new run has started: it must not count.
    pending.complete(const PronunciationResult(
        recognizedText: 'x', score: 90, similarity: 0.9, confidence: 0.9, timing: 0.9, usedFallbackLocale: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.textContaining('Avg:'), findsNothing);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
