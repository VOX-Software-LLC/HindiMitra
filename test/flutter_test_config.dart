import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hindi_mitra/l10n.dart';

/// Runs before every test file: loads assets/i18n so code under test shows
/// real UI text (as the app does at startup) instead of raw keys.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await Strings.load();
  await testMain();
}
