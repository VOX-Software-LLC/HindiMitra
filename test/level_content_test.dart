import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hindi_mitra/data/level_content.dart';
import 'package:hindi_mitra/data/models.dart';

/// The level content matches the level definitions in assets/data/reading_activities.json:
/// each level has as many items as its `count`, the word levels split their words into the
/// syllables they ask for, and no word repeats across the word levels.
void main() {
  late Map<String, List<Map<String, dynamic>>> levels;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppData.load();
    final activities = json.decode(File('assets/data/reading_activities.json').readAsStringSync()) as List;
    levels = {
      for (final a in activities.cast<Map>())
        a['id'] as String: [for (final l in (a['levels'] as List).cast<Map>()) l.cast<String, dynamic>()],
    };
  });

  test('each word level has as many words as its count, split into the syllables it asks for', () {
    for (final lv in levels['word-reading']!) {
      final id = lv['id'] as String, p = lv['params'] as Map<String, dynamic>;
      final words = wordReadingLevels[id];
      expect(words, isNotNull, reason: id);
      expect(words!.length, p['count'], reason: '$id count');
      for (final w in words) {
        expect(w.syllables.map((s) => s.text).join(), w.word, reason: '$id ${w.word}: syllables join to the word');
        expect(w.syllables.every((s) => s.text.isNotEmpty && s.romanized.isNotEmpty), isTrue, reason: '$id ${w.word}');
        expect(w.meaning, isNotEmpty, reason: '$id ${w.word}: meaning');
        if (p.containsKey('syllables')) {
          expect(w.syllables.length, p['syllables'], reason: '$id ${w.word}: syllable count');
        }
      }
    }
  });

  test('no word appears in two word levels', () {
    final all = [for (final ws in wordReadingLevels.values) for (final w in ws) w.word];
    expect(all.toSet().length, all.length);
  });

  test('each pronunciation level has as many items as its count, with every field filled in', () {
    for (final lv in levels['pronunciation']!) {
      final id = lv['id'] as String, p = lv['params'] as Map<String, dynamic>;
      final items = pronunciationItemsFor(id);
      expect(items, isNotNull, reason: id);
      expect(items!.length, p['count'], reason: '$id count');
      for (final it in items) {
        for (final key in ['hindi', 'romanized', 'pronunciation', 'type']) {
          expect(it[key], isNotEmpty, reason: '$id $key');
        }
      }
    }
  });

  test('a letter level shows exactly the letters it names, in order', () {
    for (final id in pronunciationLetters.keys) {
      final shown = [for (final it in pronunciationItemsFor(id)!) it['hindi']];
      expect(shown, pronunciationLetters[id], reason: id);
    }
  });

  test('the word levels do not repeat each other', () {
    final shown = [for (final id in ['pc06', 'pc09']) for (final it in pronunciationItemsFor(id)!) it['hindi']];
    expect(shown.toSet().length, shown.length);
  });
}
