import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

/// App UI language. English and Hindi are live; the rest are listed in
/// Settings as "coming soon". UI text comes from [Strings] via [t].
class AppLang {
  static String code = 'en';
  static bool get isHindi => code == 'hi';

  static const live = [('en', 'English', 'English'), ('hi', 'हिन्दी', 'Hindi')];
  static const upcoming = [
    ('mr', 'मराठी', 'Marathi'), ('bn', 'বাংলা', 'Bengali'), ('ta', 'தமிழ்', 'Tamil'),
    ('te', 'తెలుగు', 'Telugu'), ('gu', 'ગુજરાતી', 'Gujarati'), ('pa', 'ਪੰਜਾਬੀ', 'Punjabi'),
    ('kn', 'ಕನ್ನಡ', 'Kannada'), ('ml', 'മലയാളം', 'Malayalam'), ('ur', 'اردو', 'Urdu'),
    ('or', 'ଓଡ଼ିଆ', 'Odia'), ('es', 'Español', 'Spanish'), ('fr', 'Français', 'French'),
    ('ar', 'العربية', 'Arabic'), ('de', 'Deutsch', 'German'), ('ja', '日本語', 'Japanese'),
  ];

  /// Switches language and rebuilds every widget in place.
  static void apply(String c) {
    if (c == code) return;
    code = c;
    rebuildAllWidgets();
  }
}

/// The app's UI text, kept out of the code in `assets/i18n/<lang>.json`
/// (grouped by screen, e.g. `"storyReading": {"takeQuiz": "Take Quiz"}`).
/// Both live languages are loaded once at startup, so switching language is
/// instant. A text missing in Hindi falls back to English; a key missing
/// altogether shows the key itself instead of crashing (and the string tests
/// fail, so that never ships).
class Strings {
  static Map<String, String> _en = const {}, _hi = const {};
  static bool get loaded => _en.isNotEmpty;

  static Future<void> load() async {
    if (loaded) return;
    Future<Map<String, String>> read(String code) async {
      try {
        return flatten(json.decode(await rootBundle.loadString('assets/i18n/$code.json')) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Strings: could not load $code.json: $e');
        return const {};
      }
    }
    final (en, hi) = await (read('en'), read('hi')).wait;
    _en = en; _hi = hi;
  }

  /// `{"a": {"b": "x"}}` → `{"a.b": "x"}`.
  static Map<String, String> flatten(Map<String, dynamic> m, [String prefix = '']) => {
        for (final e in m.entries)
          if (e.value is Map<String, dynamic>)
            ...flatten(e.value as Map<String, dynamic>, '$prefix${e.key}.')
          else
            '$prefix${e.key}': '${e.value}',
      };

  static String? lookup(String key) => (AppLang.isHindi ? _hi[key] : null) ?? _en[key];
}

/// [t] for a count: `<key>One` when [n] is 1, otherwise `<key>Other`, with
/// `{n}` (and any [args]) filled in — e.g. "1 child" / "3 children".
String tn(String key, num n, [Map<String, Object?> args = const {}]) =>
    t(n == 1 ? '${key}One' : '${key}Other', {'n': n, ...args});

/// Picks between an English and a Hindi label that live in data (a
/// category's `label` / `hindi`), not in the code or the string files.
String localized(String en, String hi) => AppLang.isHindi && hi.isNotEmpty ? hi : en;

/// The UI text for [key] in the current language, with `{name}` placeholders
/// filled from [args].
String t(String key, [Map<String, Object?> args = const {}]) {
  var s = Strings.lookup(key);
  if (s == null) {
    debugPrint('Strings: missing key "$key"');
    return key;
  }
  args.forEach((k, v) => s = s!.replaceAll('{$k}', '$v'));
  return s!;
}

/// Marks every element dirty so values read during build (theme colours,
/// language) update everywhere without closing any screen.
void rebuildAllWidgets() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  void mark(Element e) { e.markNeedsBuild(); e.visitChildren(mark); }
  mark(root);
}
