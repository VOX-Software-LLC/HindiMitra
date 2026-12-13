import 'package:flutter_test/flutter_test.dart';
import 'package:hindi_mitra/l10n.dart';

/// The privacy notice and the terms must agree: the same delete button and the same contact.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Strings.load();
  });

  test('the privacy notice names the same delete button as the terms', () {
    expect(t('privacy.body'), contains(t('parentSettingsTab.deleteAccountAndData')));
  });

  test('the privacy notice and the terms give the same contact address', () {
    const contact = 'support@hindimitra.app';
    expect(t('privacy.body'), contains(contact));
    expect(t('terms.body'), contains(contact));
  });
}
