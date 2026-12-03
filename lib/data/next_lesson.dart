import '../store/app_store.dart';
import 'models.dart';

/// The lesson the "Continue learning" button opens.
class NextLesson {
  /// Route and parameters for `openScreen`.
  final String route;
  final Map<String, dynamic> params;
  /// Name of the level, e.g. "Vowels 1".
  final String name;
  /// A few of the Hindi letters the lesson covers, to show on the button's card.
  final String letters;
  final String emoji;
  const NextLesson(this.route, this.params, this.name, {this.letters = '', this.emoji = '📚'});
}

/// The next thing a learner should do, in the order a teacher would teach it:
/// first the letter-writing levels (vowels, then consonants), then the reading
/// activities one after another. Null once everything has been finished, so
/// the Home screen can say "well done" and suggest free practice.
NextLesson? nextLesson(AppStore s) {
  // Writing: the first level whose letters are not all written well yet.
  for (final section in [AppData.vowelLevels, AppData.consonantLevels]) {
    final consonants = identical(section, AppData.consonantLevels);
    for (final l in section) {
      if (AppData.levelStars(l.letterIds, s.letterProgress).completed) continue;
      // Later consonant levels are a premium feature: carry on with reading instead.
      if (consonants && l.level > 1 && !s.isPremium) break;
      final letters = [for (final id in l.letterIds) AppData.letterById(id)?.character ?? '']
          .where((c) => c.isNotEmpty).take(5).join('  ');
      return NextLesson('WritingCanvas', {
        'levelId': l.id, 'levelName': l.name, 'letterIds': l.letterIds,
        'bonusType': l.bonusType, 'timeLimit': l.timeLimit,
      }, l.name, letters: letters, emoji: l.emoji);
    }
  }
  // Reading: the first activity level not finished yet.
  for (final a in AppData.readingActivities) {
    if (a.isPremium && !s.isPremium) continue;
    for (int i = 0; i < a.levels.length; i++) {
      final st = AppData.activityLevelState(a.id, i, s.activityProgress, s.activityLevelStars);
      if (st.completed) continue;
      if (!st.unlocked) break;
      final l = a.levels[i];
      return NextLesson(a.screen, {
        'levelId': l.id, 'levelName': l.name, 'levelNumber': l.level, 'activityId': a.id, ...l.params,
      }, '${a.title} · ${l.name}', emoji: a.iconEmoji ?? l.emoji);
    }
  }
  return null;
}
