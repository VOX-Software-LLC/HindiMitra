import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/accounts.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/screens/onboarding_screen.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';

/// The opening walk-through asks how old the child is, offering the toddler
/// groups (2.5 yr+ and 2.5–4 yr) alongside the older ones.
void main() {
  late AppStore store;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppData.load();
    store = await AppStore.load();
    await Fonts.preload();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('a parent is asked the child\'s age, with toddler groups', (tester) async {
    tester.view.physicalSize = const Size(360, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: Scaffold(body: OnboardingScreen())),
    ));
    await settle(tester);

    await tester.tap(find.text('GET STARTED'));
    await settle(tester);
    await tester.tap(find.text("I'm setting up for my child"));
    await settle(tester);
    await tester.tap(find.text('CONTINUE'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Aarav');
    await settle(tester);
    await tester.tap(find.text('CONTINUE'));
    await settle(tester);

    expect(find.text('How old is your child?'), findsOneWidget);
    for (final a in kAgeGroups) {
      expect(find.text(a.$2), findsOneWidget);
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('2.5–4 yr'));
    await settle(tester);
    await tester.tap(find.text('CONTINUE'));
    await settle(tester);
    expect(find.text('Set a daily goal'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
