import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hindi_mitra/l10n.dart';

/// Keeps assets/i18n honest: every key the code asks for exists, every key in
/// the files is used somewhere, Hindi only translates keys English has, and
/// every translation keeps the same {placeholders}.
void main() {
  Map<String, String> load(String code) => Strings.flatten(
      json.decode(File('assets/i18n/$code.json').readAsStringSync()) as Map<String, dynamic>);
  final en = load('en'), hi = load('hi');

  final src = StringBuffer();
  for (final f in Directory('lib').listSync(recursive: true)) {
    if (f is File && f.path.endsWith('.dart')) src.writeln(f.readAsStringSync());
  }
  final code = src.toString();

  Set<String> placeholders(String s) => RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

  test('every key used in the code exists in en.json', () {
    final missing = <String>{};
    for (final m in RegExp(r"\b(t|tn)\('([\w.]+)'").allMatches(code)) {
      final key = m.group(2)!;
      final needed = m.group(1) == 'tn' ? ['${key}One', '${key}Other'] : [key];
      missing.addAll(needed.where((k) => !en.containsKey(k)));
    }
    expect(missing, isEmpty);
  });

  test('every key in en.json is used by the code', () {
    final literals = RegExp(r"'([a-z][A-Za-z0-9]*\.[A-Za-z0-9]+)'").allMatches(code).map((m) => m.group(1)!).toSet();
    bool used(String k) =>
        literals.contains(k) ||
        (k.endsWith('One') && literals.contains(k.substring(0, k.length - 3))) ||
        (k.endsWith('Other') && literals.contains(k.substring(0, k.length - 5)));
    expect(en.keys.where((k) => !used(k)).toList(), isEmpty);
  });

  test('hi.json only translates keys that exist in English', () {
    expect(hi.keys.where((k) => !en.containsKey(k)).toList(), isEmpty);
  });

  test('every Hindi translation keeps the English placeholders', () {
    final bad = [
      for (final e in hi.entries)
        if (!setEquals(placeholders(e.value), placeholders(en[e.key]!))) '${e.key}: ${e.value}',
    ];
    expect(bad, isEmpty);
  });

  test('no empty strings', () {
    expect([...en.entries, ...hi.entries].where((e) => e.value.trim().isEmpty && e.value.isEmpty).map((e) => e.key), isEmpty);
  });
}

bool setEquals<T>(Set<T> a, Set<T> b) => a.length == b.length && a.containsAll(b);
