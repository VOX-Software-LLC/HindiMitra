import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/screens/reading/reading_menu_screen.dart';
import 'package:hindi_mitra/screens/reading/story_reading_screen.dart';
import 'package:hindi_mitra/screens/reading/vocab_category_screen.dart';
import 'package:hindi_mitra/screens/reading/word_reading_screen.dart';
import 'package:hindi_mitra/services/speech_service.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';

/// Opens a story (speed picker, read-along bar) and a vocabulary topic (flip
/// card, word grid) on the narrowest phone and fails if anything overflows.
void main() {
  late AppStore store;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppData.load();
    store = await AppStore.load();
    await Fonts.preload();
  });

  Future<List<String>> open(WidgetTester tester, Widget screen, Future<void> Function() steps) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final overflows = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      final msg = d.exceptionAsString();
      if (msg.contains('overflowed')) overflows.add(msg.split('\n').first);
    };
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.2)), child: child!),
        home: Scaffold(body: screen),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await steps();
    await tester.pump(const Duration(milliseconds: 600));
    FlutterError.onError = prev;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    return overflows;
  }

  testWidgets('a story with the speed picker and player fits a small phone', (tester) async {
    final o = await open(tester, const StoryReadingScreen(), () async {
      await tester.tap(find.text('My Family'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Voice speed · आवाज़ की गति'), findsOneWidget);
      expect(find.text('Very slow'), findsOneWidget);
    });
    expect(o, isEmpty);
  });

  testWidgets('a vocabulary topic of cards fits a small phone', (tester) async {
    final o = await open(tester, const VocabCategoryScreen(), () async {
      await tester.tap(find.text('Colors'));
      await tester.pump(const Duration(milliseconds: 400));
      // Flip the big card to its English side.
      await tester.tap(find.text('Tap to see English'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Hear Hindi'), findsOneWidget);
    });
    expect(o, isEmpty);
  });

  testWidgets('the reading menu cards fit a small phone', (tester) async {
    final o = await open(tester, const ReadingMenuScreen(), () async {
      expect(find.text('Level 1'), findsWidgets);
    });
    expect(o, isEmpty);
  });

  testWidgets('the word reading card fits a small phone and plays in step', (tester) async {
    final o = await open(tester, const WordReadingScreen(), () async {
      expect(find.text('3 syllables'), findsOneWidget);
      await tester.tap(find.text('Play full word'));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Tap to reveal meaning'), findsOneWidget);
    });
    expect(o, isEmpty);
  });

  test('every Hindi voice follows the chosen speed and never runs faster than natural', () async {
    final before = VoiceSpeed.value;
    addTearDown(() => VoiceSpeed.value = before);
    VoiceSpeed.value = 0.6;
    expect(SpeechService.hindiPace(0.6), closeTo(0.6, 1e-9));
    expect(SpeechService.hindiPace(0.5), lessThan(0.6));
    VoiceSpeed.value = 1.0;
    expect(SpeechService.hindiPace(0.8), 1.0);
    VoiceSpeed.value = 0.4;
    expect(SpeechService.hindiPace(0.8), closeTo(0.533, 0.01));
    expect(syllableGap(delayMs: 600), greaterThan(const Duration(milliseconds: 600)));
  });
}
