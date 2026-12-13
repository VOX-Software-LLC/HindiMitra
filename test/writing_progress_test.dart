import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/screens/writing/matra_quiz_screen.dart';
import 'package:hindi_mitra/services/speech_service.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';

/// A level is done only when it was passed itself, and the matra quiz gives
/// each of its three levels its own questions and its own twist.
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

  ActivityDef matraQuiz() => AppData.writingActivities.firstWhere((a) => a.id == 'matra-quiz');

  bool done(AppStore s, int levelIndex) =>
      AppData.activityLevelState('matra-quiz', levelIndex, s.activityProgress, s.activityLevelStars).completed;

  group('activity levels are marked done only when passed', () {
    test('passing a later level does not mark the earlier ones done', () async {
      final s = await freshStore();
      s.completeActivityLevel('matra-quiz', 2);
      expect(done(s, 0), isFalse);
      expect(done(s, 1), isTrue);
      expect(done(s, 2), isFalse);
      expect(AppData.levelsCompleted(matraQuiz(), s.activityProgress, s.activityLevelStars), 1);
    });

    test('levels passed in order are each marked done', () async {
      final s = await freshStore();
      s.completeActivityLevel('matra-quiz', 1);
      s.completeActivityLevel('matra-quiz', 2);
      expect([done(s, 0), done(s, 1), done(s, 2)], [isTrue, isTrue, isFalse]);
      expect(s.activityProgress['matra-quiz'], 2);
      expect(AppData.levelsCompleted(matraQuiz(), s.activityProgress, s.activityLevelStars), 2);
    });

    test('progress saved before per-level records counts the levels passed in order', () async {
      final s = await freshStore();
      s.activityProgress['matra-quiz'] = 2;
      expect([done(s, 0), done(s, 1), done(s, 2)], [isTrue, isTrue, isFalse]);
      s.completeActivityLevel('matra-quiz', 3);
      expect([done(s, 0), done(s, 1), done(s, 2)], [isTrue, isTrue, isTrue]);
      expect(s.activityProgress['matra-quiz'], 3);
    });

    test('the level after one is opened in the same activity, and the last has none', () {
      final next = AppData.nextActivityLevel('matra-quiz', 'mq01');
      expect(next, isNotNull);
      expect(next!.screen, 'MatraQuiz');
      expect(next.params['levelId'], 'mq02');
      expect(next.params['levelNumber'], 2);
      expect(next.params['stage'], 2);
      expect(AppData.nextActivityLevel('matra-quiz', 'mq03'), isNull);
    });
  });

  group('matra quiz levels', () {
    Future<void> pumpQuiz(WidgetTester tester, AppStore s, Map<String, dynamic> params) async {
      tester.view.physicalSize = const Size(360, 690);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(home: MatraQuizScreen(params: params)),
      ));
      await tester.pump();
    }

    Future<void> dispose(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets('level 1 asks its own five questions with the sound hint, then offers the next level', (tester) async {
      final s = await freshStore();
      await pumpQuiz(tester, s, {'stage': 1, 'activityId': 'matra-quiz', 'levelId': 'mq01', 'levelNumber': 1});
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      // Each correct option, in the order the five questions come.
      for (final pick in ['ा', 'ि', 'ी', 'ु', 'ू']) {
        await tester.tap(find.text(pick));
        await tester.pump(const Duration(milliseconds: 1600));
      }
      expect(find.text('Next level'), findsOneWidget);
      expect(s.activityProgress['matra-quiz'], 1);
      expect(tester.takeException(), isNull);
      await dispose(tester);
    });

    testWidgets('level 2 gives no sound before the answer', (tester) async {
      final s = await freshStore();
      await pumpQuiz(tester, s, {'stage': 2, 'activityId': 'matra-quiz', 'levelId': 'mq02', 'levelNumber': 2});
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.byIcon(Icons.volume_up), findsNothing);
      expect(find.text('No sound hints: read the word yourself'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await dispose(tester);
    });

    testWidgets('level 3 gives 10 seconds per question and shows the answer when time runs out', (tester) async {
      final s = await freshStore();
      await pumpQuiz(tester, s, {'stage': 3, 'activityId': 'matra-quiz', 'levelId': 'mq03', 'levelNumber': 3});
      expect(find.text('10s left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('6s left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text("Time's up! Here is the answer."), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.text('2 / 5'), findsOneWidget);
      expect(s.activityProgress['matra-quiz'] ?? 0, 0);
      expect(tester.takeException(), isNull);
      await dispose(tester);
    });
  });
}
