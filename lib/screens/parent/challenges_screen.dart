import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/accounts.dart';
import '../../data/parent_hub.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/toy_button.dart';
import '../accounts/account_widgets.dart';
import 'assign_activity_screen.dart';
import 'hub_widgets.dart';
import '../../l10n.dart';

/// Every child's challenges: active ones with their progress, then won and
/// expired ones.
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final scope = ParentHubScope.of(context);
    final kids = hubChildren(s, scope.parentId);
    final all = [for (final k in kids) ...s.challengesFor(k.id)];
    final active = all.where((c) => !c.done && !c.expired).toList();
    final finished = all.where((c) => c.done || c.expired).toList()
      ..sort((a, b) => (b.completedAt ?? b.deadline ?? '').compareTo(a.completedAt ?? a.deadline ?? ''));
    return HubPage(
      title: t('challenges.challengesGoals'),
      action: SoftPill(icon: Icons.add_rounded, label: t('challenges.new'), onTap: () => pushHub(context, const CreateChallengeScreen())),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(Sp.lg),
          decoration: BoxDecoration(gradient: toneGradient(AppColors.secondary), borderRadius: BorderRadius.circular(Rad.xl2),
              boxShadow: softShadow(AppColors.secondary)),
          child: Row(children: [
            const Text('🏆', style: TextStyle(fontSize: 46)),
            const SizedBox(width: Sp.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('challenges.activeWon', {'activeCount': active.length, 'value': all.where((c) => c.done).length}),
                  style: Fonts.display(21, color: Colors.white, height: 1.15)),
              Text(t('challenges.setATargetAndA'),
                  style: Fonts.body(13.5, w: FontWeight.w600, color: Colors.white.withOpacity(0.92))),
            ])),
          ]),
        ),
        HubSection(t('challenges.active')),
        if (kids.isEmpty)
          EmptyState(emoji: '🧒', title: t('common.noChildrenYet'), message: t('challenges.addAChildFirst'))
        else if (active.isEmpty)
          EmptyState(emoji: '🎯', title: t('challenges.noActiveChallenges'),
              message: t('challenges.aSmallGoalWithA'),
              actionLabel: t('challenges.createChallenge'), onAction: () => pushHub(context, const CreateChallengeScreen()))
        else
          for (final c in active) ChallengeCard(c, showChild: kids.length > 1),
        if (finished.isNotEmpty) ...[
          HubSection(t('challenges.completed')),
          for (final c in finished) ChallengeCard(c, showChild: kids.length > 1),
        ],
      ]),
    );
  }
}

String rewardLabel(Challenge c) => switch (c.reward) {
      'badge' => t('challenges.badge', {'badgeEmoji': c.badgeEmoji}),
      'certificate' => t('challenges.certificate'),
      _ => t('challenges.stars', {'rewardStars': c.rewardStars}),
    };

class ChallengeCard extends StatelessWidget {
  final Challenge c;
  final bool showChild;
  const ChallengeCard(this.c, {super.key, this.showChild = true});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final kind = challengeKind(c.category);
    final st = s.studentById(c.studentId);
    final tone = c.done ? AppColors.success : c.expired ? AppColors.textMuted : AppColors.secondary;
    return ToyCard(
      margin: const EdgeInsets.only(bottom: Sp.sm),
      borderColor: c.done ? AppColors.success.withOpacity(0.45) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 46, height: 46, alignment: Alignment.center,
              decoration: BoxDecoration(color: tone.withOpacity(0.13), borderRadius: BorderRadius.circular(15)),
              child: Text(c.done ? '🏆' : kind.emoji, style: const TextStyle(fontSize: 23))),
          const SizedBox(width: Sp.sm + 2),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.title, style: Fonts.body(15.5, w: FontWeight.w800)),
            if (c.description.isNotEmpty) Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: Fonts.body(12.5, w: FontWeight.w600, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (showChild && st != null) Row(mainAxisSize: MainAxisSize.min, children: [
                learnerAvatar(st.name, st.avatar, size: 20), const SizedBox(width: 4),
                Text(st.name, style: Fonts.body(12, w: FontWeight.w800, color: AppColors.textSecondary)),
              ]),
              SoftPill(label: rewardLabel(c), color: const Color(0xFFB8860B)),
            ]),
          ])),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
            color: AppColors.surface,
            onSelected: (_) async {
              final ok = await confirmDialog(context, title: t('challenges.deleteChallenge'), confirmLabel: t('common.delete'),
                  cancelLabel: t('common.cancel'), destructive: true);
              if (ok) s.removeChallenge(c.id);
            },
            itemBuilder: (_) => [PopupMenuItem(value: 'delete', child: Text(t('common.delete'),
                style: Fonts.body(14, w: FontWeight.w700, color: AppColors.error)))],
          ),
        ]),
        const SizedBox(height: Sp.sm),
        ClipRRect(borderRadius: BorderRadius.circular(9999), child: LinearProgressIndicator(
            value: c.fraction, minHeight: 10, color: tone, backgroundColor: AppColors.muted)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text('${c.progress}/${c.target} ${kind.unit}', style: Fonts.body(12.5, w: FontWeight.w800))),
          Text(c.done ? t('challenges.won', {'value': shortDate(c.completedAt)})
              : c.expired ? t('challenges.timeRanOut') : c.deadline == null ? t('challenges.noTimeLimit')
              : t('challenges.ends', {'value': shortDate(c.deadline)}),
              style: Fonts.body(12, w: FontWeight.w700, color: c.expired ? AppColors.error : AppColors.textSecondary)),
        ]),
      ]),
    );
  }
}

/// Create a challenge: title and description, child, kind, target, time
/// limit, reward and a motivational message. Templates fill it in fast.
class CreateChallengeScreen extends StatefulWidget {
  const CreateChallengeScreen({super.key});
  @override
  State<CreateChallengeScreen> createState() => _CreateChallengeScreenState();
}

class _CreateChallengeScreenState extends State<CreateChallengeScreen> {
  final title = TextEditingController(), description = TextEditingController(), message = TextEditingController();
  String? childId;
  String kind = 'daily';
  int target = 7, rewardStars = 20;
  int? days = 7;
  String reward = 'stars', badgeEmoji = '🏅';
  String? error;
  Challenge? created;

  static List<(String, String, String, String, int, int)> get _templates => [
    ('📅', t('challenges.n7DayStreak'), t('challenges.n7'), 'daily', 7, 7),
    ('✍️', t('challenges.writingWeek'), t('challenges.lekhanaSaptaaha'), 'writing', 25, 7),
    ('📖', t('challenges.bookworm'), t('challenges.kitaabiiKiidaa'), 'reading', 5, 7),
    ('🎤', t('challenges.speakUp'), t('challenges.bolo'), 'speaking', 5, 14),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final scope = ParentHubScope.of(context);
      final kids = hubChildren(context.read<AppStore>(), scope.parentId);
      setState(() => childId = kids.any((k) => k.id == scope.selected.value) ? scope.selected.value : kids.firstOrNull?.id);
    });
  }

  @override
  void dispose() { title.dispose(); description.dispose(); message.dispose(); super.dispose(); }

  void _create() {
    if (title.text.trim().isEmpty) { setState(() => error = t('challenges.giveTheChallengeATitle')); return; }
    if (childId == null) { setState(() => error = t('challenges.pickAChild')); return; }
    final c = Challenge(
      id: newRecordId('ch'), studentId: childId!, parentId: ParentHubScope.of(context).parentId, title: title.text.trim(),
      description: description.text.trim(), category: kind, metric: challengeKind(kind).metric, target: target,
      deadline: days == null ? null : DateTime.now().add(Duration(days: days!)).toIso8601String().split('T').first,
      reward: reward, rewardStars: reward == 'stars' ? rewardStars : 0, badgeEmoji: badgeEmoji, message: message.text.trim(),
    );
    context.read<AppStore>().addChallenge(c);
    setState(() => created = c);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final scope = ParentHubScope.of(context);
    final kids = hubChildren(s, scope.parentId);
    if (created != null) {
      final name = s.studentById(created!.studentId)?.name ?? '';
      return HubPage(title: t('challenges.challengeSet'), scroll: false, body: HubSuccess(
        emoji: '🏆', title: t('challenges.gameOn', {'name': name}),
        message: t('challenges.isOnSHomeScreen', {'title': created!.title, 'name': name, 'value': rewardLabel(created!)}),
        actions: [ResultButton(label: t('common.done'), icon: Icons.check_rounded, onTap: () => Navigator.of(context).maybePop())],
      ));
    }
    final k = challengeKind(kind);
    return HubPage(
      title: t('challenges.createChallenge'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        fieldLabel(t('challenges.quickStart')),
        SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final tpl in _templates) Padding(padding: const EdgeInsets.only(right: 6), child: HubChip('${tpl.$1} ${localized(tpl.$2, tpl.$3)}',
              selected: title.text == localized(tpl.$2, tpl.$3), onTap: () => setState(() {
                title.text = localized(tpl.$2, tpl.$3);
                kind = tpl.$4; target = tpl.$5; days = tpl.$6;
              }))),
        ])),
        const SizedBox(height: Sp.md),
        AccountField(controller: title, label: t('challenges.challengeTitle'), hint: t('challenges.eGSuperWriterWeek'), maxLength: 40),
        AccountField(controller: description, label: t('challenges.descriptionOptional'),
            hint: t('challenges.whatShouldTheyDo'), maxLength: 120, maxLines: 2),
        if (error != null) Text(error!, style: Fonts.body(13, w: FontWeight.w700, color: AppColors.error)),
        fieldLabel(t('common.for')),
        if (kids.isEmpty) Text(t('challenges.addAChildFirst'), style: Fonts.body(14, color: AppColors.textMuted))
        else ChildSelector(kids: kids, selected: childId ?? '', onSelect: (id) => setState(() => childId = id)),
        fieldLabel(t('challenges.category')),
        HubGrid(cols: 4, narrowCols: 2, children: [
          for (final c in challengeKinds) ChoiceCard(emoji: c.emoji, title: c.label, color: AppColors.secondary, selected: kind == c.id,
              onTap: () => setState(() { kind = c.id; target = c.targets[c.targets.length ~/ 2]; })),
        ]),
        fieldLabel(t('challenges.target', {'unit': k.unit})),
        AttemptStepper(value: target, max: 100, onChanged: (v) => setState(() => target = v)),
        fieldLabel(t('challenges.timeLimit')),
        Wrap(spacing: Sp.xs, runSpacing: Sp.xs, children: [
          for (final d in <(String, int?)>[(t('challenges.n3Days'), 3), (t('challenges.n1Week'), 7), (t('challenges.n2Weeks'), 14),
              (t('challenges.n1Month'), 30), (t('challenges.noLimit'), null)])
            HubChip(d.$1, selected: days == d.$2, onTap: () => setState(() => days = d.$2)),
        ]),
        if (kind == 'daily' && days != null && target > days!) Padding(padding: const EdgeInsets.only(top: 6), child: Text(
            t('challenges.daysOfPracticeWillNot', {'target': target, 'days': days}),
            style: Fonts.body(12.5, w: FontWeight.w700, color: AppColors.error))),
        fieldLabel(t('challenges.reward')),
        HubGrid(cols: 3, narrowCols: 1, children: [
          ChoiceCard(emoji: '⭐', title: t('common.stars'), color: const Color(0xFFB8860B), selected: reward == 'stars', onTap: () => setState(() => reward = 'stars')),
          ChoiceCard(emoji: badgeEmoji, title: t('challenges.badge2'), color: AppColors.secondary, selected: reward == 'badge', onTap: () => setState(() => reward = 'badge')),
          ChoiceCard(emoji: '📜', title: t('challenges.certificate2'), color: AppColors.success, selected: reward == 'certificate',
              onTap: () => setState(() => reward = 'certificate')),
        ]),
        const SizedBox(height: Sp.sm),
        if (reward == 'stars') Wrap(spacing: Sp.xs, runSpacing: Sp.xs, children: [
          for (final n in [5, 10, 20, 50]) HubChip('+$n ⭐', selected: rewardStars == n, onTap: () => setState(() => rewardStars = n)),
        ]),
        if (reward == 'badge') Wrap(spacing: Sp.xs, runSpacing: Sp.xs, children: [
          for (final e in ['🏅', '🥇', '🦁', '🚀', '🌟', '👑', '🐘', '🦚']) HubChip(e, selected: badgeEmoji == e, onTap: () => setState(() => badgeEmoji = e)),
        ]),
        if (reward == 'certificate') Text(t('challenges.aCertificateAppearsInTheir'),
            style: Fonts.body(13, w: FontWeight.w600, color: AppColors.textSecondary)),
        fieldLabel(t('challenges.motivationalMessage')),
        AccountField(controller: message, label: '', hint: t('challenges.youVeGotThis'), maxLength: 100),
        const SizedBox(height: Sp.sm),
        ToyButton(label: t('challenges.createChallenge'), fullWidth: true, onPressed: _create,
            leading: Icon(Icons.emoji_events_rounded, size: 20, color: AppColors.textOnPrimary)),
      ]),
    );
  }
}
