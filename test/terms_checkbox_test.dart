import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hindi_mitra/data/legal.dart';
import 'package:hindi_mitra/l10n.dart';
import 'package:hindi_mitra/screens/accounts/account_gate.dart';
import 'package:hindi_mitra/services/cloud_accounts.dart';
import 'package:hindi_mitra/store/app_store.dart';
import 'package:hindi_mitra/theme/app_theme.dart';
import 'package:hindi_mitra/widgets/common.dart';

/// A signed-in parent, with no Firebase behind it.
class _SignedInParent implements User {
  @override
  String get uid => 'parent-test-uid';
  @override
  bool get isAnonymous => false;
  @override
  String? get email => 'parent@example.com';
  @override
  String? get phoneNumber => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The parent sign-in screen asks for the terms once per device, and again when
/// they change: every way in stays shut until the box is ticked.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Strings.load();
    await Fonts.preload();
  });

  /// A store as this device has saved it: [saved] replaces the shared preferences.
  Future<AppStore> loadStore([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    return AppStore.load();
  }

  Future<void> pumpGate(WidgetTester tester, AppStore store, {User? user}) async {
    tester.view.physicalSize = const Size(412, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store,
        child: MaterialApp(home: AccountGateScreen(user: user))));
    await tester.pumpAndSettle();
  }

  // The tab above the fields has the same words, so take the last one: the button.
  Finder signInButton() => find.widgetWithText(ResultButton, t('cloudSignIn.signIn')).last;
  Finder googleButton() => find.widgetWithText(ResultButton, t('cloudSignIn.continueWithGoogle'));

  testWidgets('email and Google sign-in wait for the tick', (tester) async {
    await pumpGate(tester, await loadStore());
    expect(find.text(t('terms.agreeCheckbox')), findsOneWidget);
    expect(tester.widget<ResultButton>(signInButton()).onTap, isNull);
    expect(tester.widget<ResultButton>(googleButton()).onTap, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(tester.widget<ResultButton>(signInButton()).onTap, isNotNull);
    expect(tester.widget<ResultButton>(googleButton()).onTap, isNotNull);
  });

  // Skipped while SMS sign-in is hidden (kPhoneSignInEnabled is false in the free release).
  testWidgets('mobile sign-in waits for the tick too', skip: !kPhoneSignInEnabled, (tester) async {
    await pumpGate(tester, await loadStore());
    await tester.tap(find.text(t('accountGate.useMobileInstead')));
    await tester.pumpAndSettle();
    final sendCode = find.widgetWithText(ResultButton, t('cloudSignIn.sendCode'));
    expect(tester.widget<ResultButton>(sendCode).onTap, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(tester.widget<ResultButton>(sendCode).onTap, isNotNull);
  });

  testWidgets('the terms link opens the terms and conditions', (tester) async {
    await pumpGate(tester, await loadStore());
    await tester.tap(find.text(t('terms.readTerms')));
    await tester.pumpAndSettle();
    expect(find.text(t('terms.title')), findsOneWidget);

    await tester.tap(find.text(t('terms.close')));
    await tester.pumpAndSettle();
    expect(find.text(t('terms.title')), findsNothing);
  });

  testWidgets('a tick is remembered on this device', (tester) async {
    await pumpGate(tester, await loadStore());
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getInt('termsVersion'), kTermsVersion);

    // The next visit does not ask again, and sign-in is open straight away.
    await tester.pumpWidget(const SizedBox());
    await pumpGate(tester, await AppStore.load());
    expect(find.text(t('terms.agreeCheckbox')), findsNothing);
    expect(tester.widget<ResultButton>(signInButton()).onTap, isNotNull);
  });

  testWidgets('a device that agreed to the current terms is not asked', (tester) async {
    await pumpGate(tester, await loadStore({'termsVersion': kTermsVersion}));
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(tester.widget<ResultButton>(signInButton()).onTap, isNotNull);
  });

  testWidgets('an agreement to older terms is asked again', (tester) async {
    await pumpGate(tester, await loadStore({'termsVersion': kTermsVersion - 1}));
    expect(find.text(t('terms.agreeCheckbox')), findsOneWidget);
    expect(tester.widget<ResultButton>(signInButton()).onTap, isNull);
  });

  testWidgets('a parent signed in on older terms agrees before the app opens', (tester) async {
    final store = await loadStore({'termsVersion': kTermsVersion - 1});
    final parent = store.createParent(name: 'Parent', phone: '', email: 'parent@example.com');
    store.setParentCloud(parent.id, 'parent-test-uid');
    store.setAccountUid('parent-test-uid');
    await pumpGate(tester, store, user: _SignedInParent());
    expect(find.text(t('terms.updatedTitle')), findsOneWidget);
    expect(find.widgetWithText(ResultButton, t('cloudSignIn.signIn')), findsNothing);

    // Ticking records the new version. The parent is already set up here, so the
    // set-up step returns at once; the spinner that follows never settles, so no pumpAndSettle.
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(store.termsCurrent, isTrue);
    expect((await SharedPreferences.getInstance()).getInt('termsVersion'), kTermsVersion);
  });

  // Play asks that the terms and the app agree: the terms must name the real delete button.
  test('the terms name the in-app way to delete the account', () {
    expect(t('terms.body'), contains(t('parentSettingsTab.deleteAccountAndData')));
  });
}
