import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;
import '../l10n.dart';

/// Opens every level and activity: no star requirements, no "complete the
/// previous level" rule and no Premium gate. Set to false to restore the locks.
const unlockAll = true;

class HindiLetter {
  final String id, character, romanized, pronunciation, exampleWord, exampleMeaning, group;
  final int strokeCount, order;
  final bool isFree;
  HindiLetter.fromJson(Map<String, dynamic> j)
      : id = j['id'], character = j['character'], romanized = j['romanized'],
        pronunciation = j['pronunciation'], exampleWord = j['exampleWord'],
        exampleMeaning = j['exampleMeaning'], group = j['group'],
        strokeCount = j['strokeCount'], order = j['order'], isFree = j['isFree'];
  bool get isVowel => group == 'vowel';
}

class Matra {
  final String id, symbol, vowelBase, romanized, name, pronunciation;
  /// Where the sign sits next to its letter: left, right, top or bottom.
  final String position;
  /// English sound it is like ("the 'a' in car") and a tip for children who
  /// read Hindi written in English letters (Hinglish).
  final String anchor, hinglish;
  Matra.fromJson(Map<String, dynamic> j)
      : id = j['id'], symbol = j['symbol'], vowelBase = j['vowelBase'],
        romanized = j['romanized'], name = j['name'], pronunciation = j['pronunciation'],
        position = j['position'] ?? 'right', anchor = j['anchor'] ?? '', hinglish = j['hinglish'] ?? '';
}

class MatraCombination {
  final String id, consonant, matra, combined, romanized;
  MatraCombination(this.id, this.consonant, this.matra, this.combined, this.romanized);
}

class LevelDef {
  final String id, name, hindiName, emoji, description;
  final int level, requiredStars;
  final Map<String, dynamic> params;
  final List<String> letterIds;
  final String? bonusType;
  final int? timeLimit;
  LevelDef.fromJson(Map<String, dynamic> j)
      : id = j['id'], name = j['name'], hindiName = j['hindiName'],
        emoji = j['emoji'], description = j['description'],
        level = j['level'], requiredStars = j['requiredStars'],
        params = Map<String, dynamic>.from(j['params'] ?? {}),
        letterIds = List<String>.from(j['letterIds'] ?? const []),
        bonusType = j['bonusType'], timeLimit = j['timeLimit'];
}

class ActivityDef {
  final String id, title, hindiTitle, icon, color, screen;
  final String? iconEmoji;
  final bool isPremium;
  final List<LevelDef> levels;
  ActivityDef.fromJson(Map<String, dynamic> j)
      : id = j['id'], title = j['title'], hindiTitle = j['hindiTitle'],
        icon = j['icon'] ?? '', iconEmoji = j['iconEmoji'], color = j['color'] ?? '#EE9A4C',
        screen = j['screen'], isPremium = j['isPremium'] ?? false,
        levels = (j['levels'] as List).map((e) => LevelDef.fromJson(e)).toList();
}

class Pt {
  final double x, y;
  const Pt(this.x, this.y);
}

class StrokeTemplate {
  final String letterId, character;
  final List<List<Pt>> strokes;
  StrokeTemplate.fromJson(Map<String, dynamic> j)
      : letterId = j['letterId'], character = j['character'],
        strokes = (j['strokes'] as List)
            .map((s) => (s as List).map((p) => Pt((p['x'] as num).toDouble(), (p['y'] as num).toDouble())).toList())
            .toList();
}

/// Loads and exposes all bundled JSON data (converted 1:1 from the TS sources).
class AppData {
  static late List<HindiLetter> vowels, consonants, allLetters;
  static late List<Matra> matras;
  static late Map<String, List<Map<String, String>>> matraExamples;
  static late List<ActivityDef> writingActivities, readingActivities;
  static late List<LevelDef> vowelLevels, consonantLevels;
  static late Map<String, StrokeTemplate> strokeTemplates;
  static late Set<String> audioIds;
  static Map<String, String> audioTextToId = {};
  static final Random rng = Random();

  static Future<dynamic> _j(String n) async =>
      json.decode(await rootBundle.loadString('assets/data/$n.json'));

  static Future<void> load() async {
    await Strings.load(); // UI text (assets/i18n), needed by every screen
    final l = await _j('letters');
    vowels = (l['vowels'] as List).map((e) => HindiLetter.fromJson(e)).toList();
    consonants = (l['consonants'] as List).map((e) => HindiLetter.fromJson(e)).toList();
    allLetters = [...vowels, ...consonants];
    final m = await _j('matras');
    matras = (m['matras'] as List).map((e) => Matra.fromJson(e)).toList();
    matraExamples = (m['examples'] as Map).map((k, v) => MapEntry(
        k as String, (v as List).map((e) => Map<String, String>.from(e)).toList()));
    writingActivities = (await _j('activities') as List).map((e) => ActivityDef.fromJson(e)).toList();
    readingActivities = (await _j('reading_activities') as List).map((e) => ActivityDef.fromJson(e)).toList();
    final w = await _j('writing_levels');
    vowelLevels = (w['vowels'] as List).map((e) => LevelDef.fromJson(e)).toList();
    consonantLevels = (w['consonants'] as List).map((e) => LevelDef.fromJson(e)).toList();
    final st = await _j('stroke_templates') as Map;
    strokeTemplates = st.map((k, v) => MapEntry(k as String, StrokeTemplate.fromJson(v)));
    final ac = await _j('audio_catalog') as List;
    audioIds = ac.map((e) => e['id'] as String).toSet();
    // First clip wins, so a later duplicate can never shadow a real recording.
    audioTextToId = {};
    for (final e in ac) { audioTextToId.putIfAbsent(e['text'] as String, () => e['id'] as String); }
  }

  static HindiLetter? letterById(String id) {
    for (final l in allLetters) { if (l.id == id) return l; }
    return null;
  }

  static HindiLetter? nextLetter(String id) {
    final i = allLetters.indexWhere((l) => l.id == id);
    if (i < 0 || i >= allLetters.length - 1) return null;
    return allLetters[i + 1];
  }

  static const _baseCons = ['क', 'ग', 'च', 'त', 'प', 'म', 'र', 'ल', 'स', 'न'];
  static const _baseRom = ['k', 'g', 'ch', 't', 'p', 'm', 'r', 'l', 's', 'n'];

  static List<MatraCombination> combinationsFor(String matraId) {
    final m = matras.where((x) => x.id == matraId);
    if (m.isEmpty) return [];
    final matra = m.first;
    return [
      for (int i = 0; i < _baseCons.length; i++)
        MatraCombination('$matraId-${_baseRom[i]}', _baseCons[i], matra.symbol,
            _baseCons[i] + matra.symbol, _baseRom[i] + matra.romanized)
    ];
  }

  // ── Letter pools for practice levels (the `pool` param in activities.json) ──
  static const _pools = <String, List<String>>{
    'vowels_basic': ['v01', 'v02', 'v03', 'v04', 'v05', 'v06'],
    'consonants_easy': ['c01', 'c03', 'c08', 'c16', 'c20', 'c21', 'c23', 'c25', 'c27', 'c28', 'c32', 'c33'],
    'consonants_hard': ['c04', 'c05', 'c07', 'c09', 'c10', 'c12', 'c14', 'c15', 'c17', 'c19', 'c24', 'c31', 'c34', 'c35', 'c36'],
    'ka_group': ['c01', 'c02', 'c03', 'c04', 'c05'],
    'confusing_pairs': ['c23', 'c21', 'c25', 'c24', 'c19', 'c04', 'c02', 'c27', 'c13', 'c18', 'c11', 'c16'],
  };

  /// Letter ids for a level's pool name; unknown / missing pools mean all letters.
  static List<String> poolIds(String? pool) {
    switch (pool) {
      case 'vowels': return [for (final l in vowels) l.id];
      case 'mixed':
      case 'mixed_easy': return [..._pools['vowels_basic']!, ..._pools['consonants_easy']!];
      default: return _pools[pool] ?? [for (final l in allLetters) l.id];
    }
  }

  /// [count] items drawn from [pool] like dealing cards: every item appears
  /// once before any repeats, and the same item never shows up twice in a row.
  static List<T> deck<T>(List<T> pool, int count) {
    if (pool.isEmpty) return [];
    final out = <T>[];
    while (out.length < count) {
      final round = [...pool]..shuffle(rng);
      if (out.isNotEmpty && round.length > 1 && round.first == out.last) {
        round.add(round.removeAt(0));
      }
      out.addAll(round);
    }
    return out.sublist(0, count);
  }

  // ── Level helpers (ports of writingLevels.ts / activityLevels.ts) ──
  /// Stars a level shows: each letter's best result (0-3★), so only stars
  /// actually earned count — opening a letter adds nothing. The level is
  /// completed once every letter has a 2★ write.
  static ({int earned, int total, bool completed}) levelStars(
      List<String> ids, Map<String, dynamic> progress) {
    int earned = 0; bool all = true;
    for (final id in ids) {
      final best = (progress[id]?.bestStars as int?) ?? 0;
      earned += min(best, 3);
      if (best < 2) all = false;
    }
    return (earned: earned, total: ids.length * 3, completed: all && ids.isNotEmpty);
  }

  static int sectionStars(List<LevelDef> levels, Map<String, dynamic> progress) {
    int t = 0;
    for (final l in levels) { t += levelStars(l.letterIds, progress).earned; }
    return t;
  }

  /// [played] holds ids of levels already finished once (they stay open even
  /// if the star rules change).
  static bool isLevelUnlocked(LevelDef lvl, List<LevelDef> all, Map<String, dynamic> progress,
      {Map<String, int> played = const {}}) {
    if (unlockAll || lvl.requiredStars == 0 || played.containsKey(lvl.id)) return true;
    return sectionStars(all, progress) >= lvl.requiredStars;
  }

  /// [completed] holds how many levels were passed in order from the first
  /// (the mark that moves on); [best] holds the stars actually earned per
  /// level ('<activityId>#<level>'), written only when that level is passed.
  /// A level is done only when its own record exists. An activity that has no
  /// per-level records yet (saved before they existed) counts the levels
  /// passed in order instead. A level not played shows no stars.
  static ({bool unlocked, bool completed, int stars}) activityLevelState(
      String activityId, int levelIndex, Map<String, int> completed, [Map<String, int> best = const {}]) {
    final h = completed[activityId] ?? 0;
    final unlocked = unlockAll || levelIndex == 0 || h >= levelIndex;
    final key = '$activityId#${levelIndex + 1}';
    final done = hasLevelRecords(activityId, best) ? best.containsKey(key) : levelIndex < h;
    final stars = (best[key] ?? (done ? 3 : 0)).clamp(0, 3);
    return (unlocked: unlocked, completed: done, stars: stars);
  }

  /// Whether [activityId] has any per-level record in [best].
  static bool hasLevelRecords(String activityId, Map<String, int> best) {
    final prefix = '$activityId#';
    return best.keys.any((k) => k.startsWith(prefix));
  }

  /// How many levels of [a] are actually passed (not just the highest reached).
  static int levelsCompleted(ActivityDef a, Map<String, int> completed, Map<String, int> best) {
    var n = 0;
    for (int i = 0; i < a.levels.length; i++) {
      if (activityLevelState(a.id, i, completed, best).completed) n++;
    }
    return n;
  }

  /// The level after the one ([activityId], [levelId]) in the same activity,
  /// as the screen and the params to open it with; null after the last level.
  static ({String screen, Map<String, dynamic> params})? nextActivityLevel(String? activityId, String? levelId) {
    if (activityId == null || levelId == null) return null;
    for (final a in [...writingActivities, ...readingActivities]) {
      if (a.id != activityId) continue;
      final i = a.levels.indexWhere((l) => l.id == levelId);
      if (i < 0 || i + 1 >= a.levels.length) return null;
      final next = a.levels[i + 1];
      return (
        screen: a.screen,
        params: {'levelId': next.id, 'levelName': next.name, 'levelNumber': next.level, 'activityId': a.id, ...next.params},
      );
    }
    return null;
  }

  /// Stars for a quiz result: 3★ at 90 %+, 2★ at 70 %+, 1★ at 50 %+ (a pass).
  static int quizStars(int correct, int total) {
    if (total <= 0) return 0;
    final pct = correct * 100 / total;
    return pct >= 90 ? 3 : pct >= 70 ? 2 : pct >= 50 ? 1 : 0;
  }
}
