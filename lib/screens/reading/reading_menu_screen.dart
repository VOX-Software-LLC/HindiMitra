import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/models.dart';
import '../../routes.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/menu_tiles.dart';
import '../../widgets/common.dart';
import '../../widgets/icons.dart';
import '../../widgets/toy_button.dart';
import '../../l10n.dart';

const _levelColors = [
  Color(0xFFFF6B6B), Color(0xFFFF9F43), Color(0xFFFECA57), Color(0xFF48DBFB), Color(0xFF0ABDE3),
  Color(0xFF10AC84), Color(0xFFEE5A24), Color(0xFF6C5CE7), Color(0xFFFD79A8), Color(0xFFD4AC0D),
];

/// ReadingMenuScreen.tsx — 16+ reading activities x 10 levels.
class ReadingMenuScreen extends StatefulWidget {
  const ReadingMenuScreen({super.key});
  @override
  State<ReadingMenuScreen> createState() => _ReadingMenuScreenState();
}

class _ReadingMenuScreenState extends State<ReadingMenuScreen> {
  final Map<String, bool> expanded = {};

  void _onLevel(ActivityDef a, LevelDef level, int idx) {
    final s = context.read<AppStore>();
    final st = AppData.activityLevelState(a.id, idx, s.activityProgress, s.activityLevelStars);
    if (!st.unlocked) {
      showInfoDialog(context, t('readingMenu.levelLocked', {'level': level.level}),
          t('readingMenu.completeLevelFirstToUnlock', {'value': level.level - 1, 'name': level.name}), actions: [(t('readingMenu.gotIt'), null)]);
      return;
    }
    if (a.isPremium && !s.isPremium) {
      showInfoDialog(context, t('readingMenu.premiumFeature'),
          t('readingMenu.isAPremiumFeatureUpgrade', {'title': a.title}),
          actions: [(t('readingMenu.notNow'), null), (t('readingMenu.viewPlans'), () => openScreen(context, 'Paywall'))]);
      return;
    }
    openScreen(context, a.screen, {
      'levelId': level.id, 'levelName': level.name, 'levelNumber': level.level,
      'activityId': a.id, ...level.params,
    });
  }

  @override
  Widget build(BuildContext context) {
    final (totalStars, totalLevels) = context.select<AppStore, (int, int)>((store) => (
          store.totalStars,
          AppData.readingActivities.fold<int>(0, (sum, a) => sum + (store.activityProgress[a.id] ?? 0)),
        ));
    final s = context.read<AppStore>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: screenScroll(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.xxl),
          child: Column(children: [
            HeroBanner(
              color: AppColors.readingModule,
              icon: const Icon(Icons.menu_book_rounded, size: 30, color: Colors.white),
              title: t('readingMenu.padhnaaSiikhen'), subtitle: t('readingMenu.learnToRead'),
              stats: [('$totalLevels', t('readingMenu.levels')), ('${AppData.readingActivities.length}', t('readingMenu.activities')), ('$totalStars', t('common.stars2'))],
            ),
            const SizedBox(height: Sp.sm),
            for (final a in AppData.readingActivities) _accordion(a, s),
            Padding(padding: const EdgeInsets.symmetric(vertical: Sp.lg), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.auto_awesome_outlined, size: 20, color: AppColors.textMuted), const SizedBox(width: Sp.sm),
              Flexible(child: Text(t('readingMenu.moreStoriesAndGrammarGames'), style: Fonts.body(12, color: AppColors.textMuted))),
            ])),
          ]),
        ),
      ),
    );
  }

  Widget _accordion(ActivityDef a, AppStore s) {
    final color = hexColor(a.color);
    final done = s.activityProgress[a.id] ?? 0;
    final stars = [for (int i = 0; i < a.levels.length; i++) AppData.activityLevelState(a.id, i, s.activityProgress, s.activityLevelStars).stars].fold<int>(0, (x, y) => x + y);
    final locked = a.isPremium && !s.isPremium;
    final open = expanded[a.id] ?? false;
    final next = done.clamp(0, a.levels.length - 1);
    return Column(children: [
      _ActivityCard(
        leading: a.iconEmoji != null
            ? Text(a.iconEmoji!, style: const TextStyle(fontSize: 30))
            : Icon(ionIcon(a.icon), size: 30, color: Colors.white),
        color: color, hindiTitle: a.hindiTitle, title: a.title,
        done: done, total: a.levels.length, stars: stars, locked: locked, open: open,
        nextLevel: a.levels.isEmpty ? null : a.levels[next].level,
        onPlay: a.levels.isEmpty ? null : () => _onLevel(a, a.levels[next], next),
        onTap: () => setState(() => expanded[a.id] = !open),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200), curve: Curves.easeInOut,
        child: open
            ? Padding(padding: const EdgeInsets.only(top: Sp.sm), child: Column(children: [
                for (int i = 0; i < a.levels.length; i++)
                  Padding(padding: const EdgeInsets.only(bottom: Sp.sm), child: _levelCard(a, a.levels[i], i, s, locked)),
              ]))
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }

  Widget _levelCard(ActivityDef a, LevelDef level, int index, AppStore s, bool premiumLocked) {
    final st = AppData.activityLevelState(a.id, index, s.activityProgress, s.activityLevelStars);
    final color = _levelColors[index % _levelColors.length];
    final isLocked = !st.unlocked || (premiumLocked && index > 0);
    final hasTime = level.params['timeLimit'] != null && level.params['timeLimit'] != 0;
    final boss = level.level == 10;
    return LevelTile(
      number: level.level, color: color, isLocked: isLocked, completed: st.completed,
      onTap: () => _onLevel(a, level, index),
      info: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(level.emoji, style: const TextStyle(fontSize: 18)),
          Text(level.name, style: Fonts.display(15, w: FontWeight.w700, color: isLocked ? AppColors.textSecondary : AppColors.textPrimary)),
          if (boss) LevelTag(t('readingMenu.boss'), color) else if (hasTime) LevelTag(t('readingMenu.timed'), color),
        ]),
        Padding(padding: const EdgeInsets.only(top: 1),
            child: Text(level.hindiName, style: Fonts.hindi(12, color: isLocked ? AppColors.textMuted : AppColors.readingModule))),
        Padding(padding: const EdgeInsets.only(top: 3),
            child: Text(level.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Fonts.body(12, color: AppColors.textSecondary, w: FontWeight.w500))),
        if (!isLocked) LevelStars(color: color, ratio: st.stars / 3, filled: [for (int k = 1; k <= 3; k++) st.stars >= k]),
        if (isLocked && premiumLocked && index > 0) LevelHint(t('readingMenu.premiumRequired'), AppColors.secondary),
        if (isLocked && !premiumLocked) LevelHint(t('readingMenu.completeLevelFirst', {'value': level.level - 1}), Palette.light.pink),
      ]),
    );
  }
}

/// A reading activity: coloured icon, Hindi and English name, a segment per
/// level, stars, and a button that opens the next level straight away.
/// Tapping the card shows every level.
class _ActivityCard extends StatelessWidget {
  final Widget leading;
  final Color color;
  final String hindiTitle, title;
  final int done, total, stars;
  final bool locked, open;
  final int? nextLevel;
  final VoidCallback? onPlay;
  final VoidCallback onTap;
  const _ActivityCard({required this.leading, required this.color, required this.hindiTitle, required this.title,
      required this.done, required this.total, required this.stars, required this.locked, required this.open,
      required this.nextLevel, required this.onPlay, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final finished = total > 0 && done >= total;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.only(top: Sp.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Rad.xl),
          border: Border.all(color: open ? color.withOpacity(0.6) : AppColors.border, width: open ? 1.5 : 1),
          boxShadow: toyShadow(AppColors.toyShadowColor, open ? 6 : 4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // A soft wash of the activity colour behind the icon corner.
          Positioned(left: -40, top: -40, child: Container(width: 150, height: 150,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.08)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.sm, Sp.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 58, height: 58, alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: toneGradient(color), borderRadius: BorderRadius.circular(18),
                      boxShadow: toyShadow(shade(color, 0.25), 3)),
                  child: leading,
                ),
                const SizedBox(width: Sp.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hindiTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.hindi(21, height: 1.25)),
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Fonts.body(13, w: FontWeight.w700, color: AppColors.textSecondary)),
                ])),
                if (locked) Container(
                  margin: const EdgeInsets.only(right: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.secondary.withOpacity(0.12), borderRadius: BorderRadius.circular(9999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.lock_rounded, size: 12, color: AppColors.secondary), const SizedBox(width: 3),
                    Text(t('readingMenu.premium'), style: Fonts.body(11, w: FontWeight.w800, color: AppColors.secondary)),
                  ]),
                ),
                AnimatedRotation(
                  turns: open ? 0.5 : 0, duration: const Duration(milliseconds: 220),
                  child: Icon(Icons.keyboard_arrow_down_rounded, size: 26, color: AppColors.textSecondary),
                ),
              ]),
              const SizedBox(height: Sp.md),
              // One segment per level.
              Row(children: [
                for (int i = 0; i < total; i++) Expanded(child: Container(
                  height: 6, margin: EdgeInsets.only(right: i == total - 1 ? Sp.sm : 3),
                  decoration: BoxDecoration(
                    gradient: i < done ? toneGradient(color) : null,
                    color: i < done ? null : i == done ? color.withOpacity(0.30) : AppColors.border.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(9999)),
                )),
              ]),
              const SizedBox(height: Sp.sm),
              Row(children: [
                Icon(Icons.star_rounded, size: 18, color: stars > 0 ? AppColors.warning : AppColors.border),
                const SizedBox(width: 2),
                Text('$stars', style: Fonts.body(13, w: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(width: Sp.md),
                Expanded(child: Text(t('readingMenu.levelsDone', {'done': done, 'total': total}), maxLines: 1,
                    overflow: TextOverflow.ellipsis, style: Fonts.body(12.5, w: FontWeight.w700, color: AppColors.textSecondary))),
                const SizedBox(width: Sp.sm),
                if (finished)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: 7),
                    decoration: BoxDecoration(color: AppColors.success.withOpacity(0.14), borderRadius: BorderRadius.circular(9999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.success), const SizedBox(width: 4),
                      Text(t('readingMenu.allDone'), style: Fonts.body(12.5, w: FontWeight.w800, color: AppColors.successDark)),
                    ]),
                  )
                else if (nextLevel != null)
                  GestureDetector(
                    onTap: onPlay,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(Sp.md, 7, 10, 7),
                      decoration: BoxDecoration(gradient: toneGradient(color), borderRadius: BorderRadius.circular(9999),
                          boxShadow: toyShadow(shade(color, 0.25), 3)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(t('readingMenu.playLevel', {'level': nextLevel}),
                            style: Fonts.body(12.5, w: FontWeight.w800, color: Colors.white)),
                        const SizedBox(width: 2),
                        const Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white),
                      ]),
                    ),
                  ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
