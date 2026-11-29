import 'package:flutter/material.dart';
import '../store/app_store.dart';
import '../theme/palette.dart';
import '../widgets/badge_reveal.dart';
import 'models.dart';
import '../l10n.dart';

/// How far the child is towards a badge: [done] of [goal], plus a short
/// "what's left" line. [tracked] is false for badges the app cannot measure yet.
class BadgeProgress {
  final int done, goal;
  final String left;
  final bool tracked;
  const BadgeProgress(this.done, this.goal, this.left, {this.tracked = true});
  double get fraction => goal <= 0 ? 0 : (done / goal).clamp(0.0, 1.0);
  bool get complete => tracked && done >= goal;
}

class BadgeDef {
  final BadgeInfo info;
  final String category; // Writing | Streaks | Milestones
  final BadgeProgress Function(AppStore) progress;
  const BadgeDef(this.info, this.category, this.progress);
  bool earned(AppStore s) => progress(s).complete;
}

const _violet = Color(0xFF6E4EDF);
/// Category ids used for filtering; [badgeCategoryLabel] gives the text shown.
const badgeCategories = ['All', 'Writing', 'Streaks', 'Milestones'];

String badgeCategoryLabel(String id) => switch (id) {
      'Writing' => t('badges.writing'),
      'Streaks' => t('badges.streaks'),
      'Milestones' => t('badges.milestones'),
      _ => t('common.all'),
    };

/// Progress toward [goal]; [moreKey] names the "… {n} more …" text (with
/// One/Other forms) shown until it is done.
BadgeProgress _count(int done, int goal, String moreKey) {
  final left = (goal - done).clamp(0, goal);
  return BadgeProgress(done.clamp(0, goal), goal, left == 0 ? t('badges.done') : tn(moreKey, left));
}

int _masteredVowels(AppStore s) => AppData.vowels.where((v) => s.letterProgress[v.id]?.mastered == true).length;

/// Rebuilt on each use so names follow the app language.
List<BadgeDef> get badgeDefs => [
  BadgeDef(BadgeInfo('first-letter', t('badges.firstLetter'), t('badges.pahalaaAkshara'), t('badges.completeYourFirstLetterPractice'), 'ribbon', AppColors.primary),
      'Writing', (s) => _count(s.totalStars > 0 ? 1 : 0, 1, 'badges.practiseLetters')),
  BadgeDef(BadgeInfo('vowel-master', t('badges.vowelMaster'), t('badges.svaraGuru'), t('badges.masterAll13Vowels'), 'medal', AppColors.readingModule),
      'Writing', (s) => _count(_masteredVowels(s), AppData.vowels.length, 'badges.masterVowels')),
  BadgeDef(BadgeInfo('speed-writer', t('badges.speedWriter'), t('badges.tejLekhaka'), t('badges.completeALetterInUnder'), 'flash', AppColors.secondary),
      'Writing', (s) => BadgeProgress(0, 1, t('badges.comingSoon'), tracked: false)),
  BadgeDef(BadgeInfo('perfect-score', t('badges.perfectScore'), t('badges.puurnaAnka'), t('badges.n3StarsOnAll4'), 'diamond', _violet),
      'Writing', (s) => BadgeProgress(0, 1, t('badges.comingSoon'), tracked: false)),
  BadgeDef(BadgeInfo('consonant-master', t('badges.consonantPro'), t('badges.vynjanaGuru'), t('badges.practiceAllConsonantGroups'), 'shield-checkmark', Color(0xFF8E24AA)),
      'Writing', (s) => _count(s.letterProgress.length, 25, 'badges.practiseLetters')),
  BadgeDef(BadgeInfo('word-wizard', t('badges.wordWizard'), t('badges.shabdaJaaduugara'), t('badges.build20WordsCorrectly'), 'construct', Color(0xFF00897B)),
      'Writing', (s) => BadgeProgress(0, 20, t('badges.comingSoon'), tracked: false)),
  BadgeDef(BadgeInfo('streak-7', t('badges.streak7'), t('badges.n7'), t('badges.n7DayPracticeStreak'), 'flame', AppColors.primary),
      'Streaks', (s) => _count(s.currentStreak, 7, 'badges.practiseDays')),
  BadgeDef(BadgeInfo('streak-30', t('badges.monthlyStreak'), t('badges.n30'), t('badges.n30DayPracticeStreak'), 'bonfire', Color(0xFFE65100)),
      'Streaks', (s) => _count(s.currentStreak, 30, 'badges.practiseDays')),
  BadgeDef(BadgeInfo('night-owl', t('badges.nightOwl'), t('badges.raataKaaUlluu'), t('badges.practiceAfter9Pm'), 'moon', Color(0xFF5C6BC0)),
      'Streaks', (s) => DateTime.now().hour >= 21
          ? BadgeProgress(1, 1, t('badges.done')) : BadgeProgress(0, 1, t('badges.practiseAfter9Pm'))),
  BadgeDef(BadgeInfo('early-bird', t('badges.earlyBird'), t('badges.subahaKiiChidiyaa'), t('badges.practiceBefore7Am'), 'sunny', Color(0xFFFF9800)),
      'Streaks', (s) => DateTime.now().hour < 7
          ? BadgeProgress(1, 1, t('badges.done')) : BadgeProgress(0, 1, t('badges.practiseBefore7Am'))),
  BadgeDef(BadgeInfo('100-stars', t('badges.n100Stars'), t('badges.n100'), t('badges.earn100StarsTotal'), 'star', AppColors.starGold),
      'Milestones', (s) => _count(s.totalStars, 100, 'badges.earnStars')),
  BadgeDef(BadgeInfo('500-stars', t('badges.n500Stars'), t('badges.n500'), t('badges.earn500StarsTotal'), 'star-half', Color(0xFFFFC107)),
      'Milestones', (s) => _count(s.totalStars, 500, 'badges.earnStars')),
  BadgeDef(BadgeInfo('reading-star', t('badges.readingStar'), t('badges.pathanaSitaaraa'), t('badges.complete10ReadingActivities'), 'book', AppColors.readingModule),
      'Milestones', (s) => _count(s.todayPracticeCount, 10, 'badges.completeActivities')),
  BadgeDef(BadgeInfo('1000-points', t('badges.pointMaster'), t('badges.ankaRaajaa'), t('badges.earn1000Points'), 'trophy', AppColors.secondary),
      'Milestones', (s) => _count(s.totalPoints, 1000, 'badges.earnPoints')),
];

BadgeDef? badgeById(String id) {
  for (final b in badgeDefs) { if (b.info.id == id) return b; }
  return null;
}
