import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/next_lesson.dart';
import '../store/app_store.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import '../widgets/toy_button.dart';
import '../widgets/common.dart';
import 'app_shell.dart';
import '../routes.dart';
import '../widgets/hindi_name.dart';
import '../widgets/profile_menu.dart';
import 'accounts/important_info.dart';
import '../l10n.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<AppStore>().updateStreak());
  }

  @override
  Widget build(BuildContext context) {
    final userName = context.select<AppStore, String>((s) => s.userName);
    final (todayCount, dailyGoal) = context.select<AppStore, (int, int)>((s) => (s.todayPracticeCount, s.dailyGoal));
    // The lesson to continue with changes when progress does.
    final next = context.select<AppStore, NextLesson?>((s) => nextLesson(s), );
    void goPlay() => AppShell.of(context)?.goPlay();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.xxl),
          child: Center(
            child: ConstrainedBox(
              // One simple column, like a phone app, even on a wide screen.
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const _HomeHeader(),
                const SizedBox(height: Sp.md),
                _ContinueCard(userName: userName, next: next,
                    onContinue: () => next != null ? openScreen(context, next.route, next.params) : goPlay()),
                const SizedBox(height: Sp.md),
                // Three clear choices, nothing else to decide between.
                Row(children: [
                  Expanded(child: _ChoiceTile(emoji: '✍️', label: t('learn.write'), tone: AppColors.primary,
                      onTap: () => AppShell.of(context)?.goLearn(0))),
                  const SizedBox(width: Sp.sm),
                  Expanded(child: _ChoiceTile(emoji: '📖', label: t('learn.read'), tone: AppColors.readingModule,
                      onTap: () => AppShell.of(context)?.goLearn(1))),
                  const SizedBox(width: Sp.sm),
                  Expanded(child: _ChoiceTile(emoji: '🎮', label: t('appShell.play'), tone: const Color(0xFF13A89E),
                      onTap: goPlay)),
                ]),
                const HomeworkCard(),
                const SizedBox(height: Sp.md),
                _GoalCard(current: todayCount, goal: dailyGoal, tall: false, onTap: next != null
                    ? () => openScreen(context, next.route, next.params) : goPlay),
                const SizedBox(height: Sp.md),
                const _StreakCard(),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one big thing on Home: what to do next, with a single large button.
class _ContinueCard extends StatelessWidget {
  final String userName; final NextLesson? next; final VoidCallback onContinue;
  const _ContinueCard({required this.userName, required this.next, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final done = next == null;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(Sp.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color.lerp(AppColors.primary, Colors.white, 0.18)!, AppColors.primary, shade(AppColors.primary, 0.08)]),
        borderRadius: BorderRadius.circular(Rad.xl2), boxShadow: softShadow(AppColors.primary)),
      child: Stack(children: [
        Positioned(top: -10, right: -8, child: Opacity(opacity: 0.18,
            child: Text(done ? '🎉' : next!.emoji, style: const TextStyle(fontSize: 96)))),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('home.namaste', {'userName': userName}),
              style: Fonts.body(14, w: FontWeight.w800, color: AppColors.textOnPrimary.withOpacity(0.95))),
          const SizedBox(height: 4),
          Text(done ? t('home.allDone') : t('home.continueLearning'),
              style: Fonts.display(30, color: AppColors.textOnPrimary, height: 1.15)),
          const SizedBox(height: 4),
          Text(done ? t('home.allDoneNote') : t('home.nextLesson', {'name': next!.name}),
              style: Fonts.body(15, w: FontWeight.w600, color: AppColors.textOnPrimary.withOpacity(0.95), height: 1.35)),
          if (!done && next!.letters.isNotEmpty) ...[
            const SizedBox(height: Sp.sm),
            Text(next!.letters, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Fonts.hindi(40, color: AppColors.textOnPrimary, height: 1.2)),
          ],
          const SizedBox(height: Sp.md),
          Pressable(
            onTap: onContinue,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(9999),
                  boxShadow: toyShadow(AppColors.primaryDark, 5)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.play_arrow_rounded, size: 30, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(done ? t('home.keepPractising') : t('home.continueButton'),
                    style: Fonts.display(22, color: AppColors.primary)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// A big, plain choice: emoji above a one-word label.
class _ChoiceTile extends StatelessWidget {
  final String emoji, label; final Color tone; final VoidCallback onTap;
  const _ChoiceTile({required this.emoji, required this.label, required this.tone, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(button: true, label: label, child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Sp.md),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl),
              border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
          child: Column(children: [
            Container(width: 56, height: 56, alignment: Alignment.center,
                decoration: BoxDecoration(gradient: toneGradient(tone), shape: BoxShape.circle,
                    boxShadow: toyShadow(shade(tone), 3)),
                child: Text(emoji, style: const TextStyle(fontSize: 28))),
            const SizedBox(height: 8),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Fonts.display(17, color: AppColors.textPrimary)),
          ]),
        ),
      ));
}

/// Today's practice goal: a progress ring and a nudge to keep going. [tall]
/// is the column version that sits beside the hero on wide screens.
/// Avatar (opens Profile), name in English and Hindi, a Rewards chip and Settings.
class _HomeHeader extends StatefulWidget {
  const _HomeHeader();
  @override
  State<_HomeHeader> createState() => _HomeHeaderState();
}

/// Avatar + name open the profile drop-down (score, profile, switch learner,
/// parent zone, settings, help); the Rewards chip stays on the bar.
class _HomeHeaderState extends State<_HomeHeader> {
  final _anchor = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final (userName, avatar, stars) =
        context.select<AppStore, (String, String, int)>((s) => (s.userName, s.avatar, s.totalStars));
    final streak = context.select<AppStore, int>((s) => s.currentStreak);
    return Row(children: [
      Expanded(child: Tooltip(message: t('home.profileMenu'), child: Pressable(
        onTap: () => showProfileMenu(context, _anchor),
        child: Row(key: _anchor, children: [
          Container(
            width: 52, height: 52, alignment: Alignment.center,
            decoration: BoxDecoration(gradient: toneGradient(AppColors.primary), shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 3), boxShadow: toyShadow(AppColors.primaryDark, 3)),
            child: avatar.isNotEmpty
                ? Text(avatar, style: const TextStyle(fontSize: 26))
                : Text(userName.isEmpty ? '?' : userName[0].toUpperCase(),
                    style: Fonts.display(22, color: AppColors.textOnPrimary)),
          ),
          const SizedBox(width: Sp.sm + 4),
          Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(userName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fonts.display(20, height: 1.15)),
            HindiNameLine(color: AppColors.textSecondary, size: 15),
          ])),
          const SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded, size: 26, color: AppColors.textSecondary),
        ]),
      ))),
      const SizedBox(width: Sp.sm),
      Tooltip(message: t('home.dayStreak', {'streak': streak}), child: Container(
        height: 44, padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
            color: streak > 0 ? const Color(0xFFFFF1E3) : AppColors.surface,
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(color: streak > 0 ? const Color(0xFFFFC48A) : AppColors.border),
            boxShadow: toyShadow(AppColors.toyShadowColor, 2)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.local_fire_department_rounded, size: 20,
              color: streak > 0 ? const Color(0xFFF26B1D) : AppColors.textMuted),
          const SizedBox(width: 2),
          Text('$streak', style: Fonts.body(15, w: FontWeight.w800)),
        ]),
      )),
      const SizedBox(width: Sp.sm),
      Pressable(
        onTap: () => openScreen(context, 'Rewards'),
        child: Container(
          height: 44, padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 2)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.emoji_events_rounded, size: 20, color: AppColors.starGold),
            const SizedBox(width: 4),
            Text('$stars', style: Fonts.body(15, w: FontWeight.w800)),
          ]),
        ),
      ),
    ]);
  }
}

class _GoalCard extends StatelessWidget {
  final int current, goal; final bool tall; final VoidCallback onTap;
  const _GoalCard({required this.current, required this.goal, required this.tall, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final done = current >= goal;
    final left = (goal - current).clamp(0, goal);
    final title = Text(t('home.todaySGoal'), style: Fonts.display(tall ? 22 : 18, height: 1.2));
    final msg = Text(
        done ? t('home.goalReachedShabaash') : tn('home.morePracticesToGoal', left),
        maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: tall ? TextAlign.center : TextAlign.start,
        style: Fonts.body(13, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.35));
    final decoration = BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(tall ? Rad.xl2 : Rad.xl),
        border: Border.all(color: done ? AppColors.success.withOpacity(0.5) : AppColors.border),
        boxShadow: toyShadow(AppColors.toyShadowColor, tall ? 4 : 3));
    if (!tall) {
      return Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(Sp.md), decoration: decoration,
          child: Row(children: [
            DailyGoalRing(current: current, goal: goal, size: 56, strokeWidth: 6),
            const SizedBox(width: Sp.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 2), msg])),
            Icon(Icons.chevron_right_rounded, size: 26, color: AppColors.textSecondary),
          ]),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(Sp.lg), decoration: decoration,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        title,
        const SizedBox(height: Sp.md),
        DailyGoalRing(current: current, goal: goal, size: 112, strokeWidth: 10),
        const SizedBox(height: Sp.md),
        msg,
        const SizedBox(height: Sp.md),
        ToyButton(label: done ? t('home.keepPractising') : t('home.practiceNow'), size: ToySize.sm, variant: done ? ToyVariant.success : ToyVariant.primary,
            onPressed: onTap, trailing: Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textOnPrimary)),
      ]),
    );
  }
}

/// The day streak, front and centre: how many days in a row, the best run so
/// far, and this week at a glance (🔥 on streak days, a tick when there was
/// practice, today ringed). Nudges the child when today still needs practice.
class _StreakCard extends StatelessWidget {
  const _StreakCard();

  static const _flame = Color(0xFFF26B1D);
  static String _iso(DateTime d) => d.toIso8601String().split('T').first;

  @override
  Widget build(BuildContext context) {
    final (streak, best, last, practiced, todayCount) = context.select<AppStore, (int, int, String?, List<String>, int)>(
        (s) => (s.currentStreak, s.longestStreak, s.lastActiveDate, s.practicedDates, s.todayPracticeCount));
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final todayIso = _iso(today);
    final practicedSet = practiced.toSet();
    // Days covered by the current streak: [last - streak + 1, last].
    final lastDay = last == null ? null : DateTime.tryParse('${last}T00:00:00Z');
    bool onStreak(DateTime d) =>
        lastDay != null && streak > 0 && !d.isAfter(lastDay) && lastDay.difference(d).inDays < streak;
    // Monday-first week containing today.
    final monday = today.subtract(Duration(days: today.weekday - 1));
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final practisedToday = practicedSet.contains(todayIso) || todayCount > 0;

    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFFFFF4E8), Color(0xFFFFE6CC)]),
        borderRadius: BorderRadius.circular(Rad.xl),
        border: Border.all(color: const Color(0xFFFFCF9E)),
        boxShadow: toyShadow(const Color(0xFFE9B887), 3),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 52, height: 52, alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFB25B), _flame]),
              borderRadius: BorderRadius.circular(16),
              boxShadow: toyShadow(const Color(0xFFC4561A), 3)),
            child: const Icon(Icons.local_fire_department_rounded, size: 32, color: Colors.white),
          ),
          const SizedBox(width: Sp.sm + 4),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text('$streak', style: Fonts.display(30, color: const Color(0xFF7A3A0C), height: 1.1)),
              const SizedBox(width: 6),
              Flexible(child: Text(t('home.dayStreak2'),
                  style: Fonts.display(17, color: const Color(0xFF7A3A0C)))),
            ]),
            Text(tn('home.streakBest', best, {'streak': streak}),
                style: Fonts.body(12.5, w: FontWeight.w700, color: const Color(0xFF9A5A2A))),
          ])),
        ]),
        const SizedBox(height: Sp.md),
        Row(children: [
          for (int i = 0; i < 7; i++) Expanded(child: Builder(builder: (_) {
            final d = monday.add(Duration(days: i));
            final iso = _iso(d);
            final isToday = iso == todayIso;
            final future = d.isAfter(today);
            final fire = onStreak(d);
            final did = practicedSet.contains(iso);
            return Column(children: [
              Text(names[i], style: Fonts.body(11.5, w: FontWeight.w800,
                  color: isToday ? const Color(0xFF7A3A0C) : const Color(0xFFB07A50))),
              const SizedBox(height: 4),
              Container(
                width: 34, height: 34, alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fire ? _flame : future ? Colors.white.withOpacity(0.45) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: isToday ? const Color(0xFF7A3A0C) : const Color(0xFFFFCF9E), width: isToday ? 2.5 : 1),
                ),
                child: fire
                    ? const Icon(Icons.local_fire_department_rounded, size: 19, color: Colors.white)
                    : did
                        ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF2E9E5B))
                        : null,
              ),
              const SizedBox(height: 3),
              Container(width: 5, height: 5, decoration: BoxDecoration(
                  shape: BoxShape.circle, color: did ? const Color(0xFF2E9E5B) : Colors.transparent)),
            ]);
          })),
        ]),
        const SizedBox(height: Sp.sm),
        Row(children: [
          Icon(practisedToday ? Icons.check_circle_rounded : Icons.notifications_active_outlined, size: 16,
              color: practisedToday ? const Color(0xFF2E9E5B) : const Color(0xFFB0581E)),
          const SizedBox(width: 6),
          Expanded(child: Text(
            practisedToday
                ? t('home.youPractisedTodayComeBack')
                : t('home.practiseOneActivityTodayTo'),
            style: Fonts.body(12.5, w: FontWeight.w700, color: const Color(0xFF8A4B1E)))),
        ]),
      ]),
    );
  }
}
