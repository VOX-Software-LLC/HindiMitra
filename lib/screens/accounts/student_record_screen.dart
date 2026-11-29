import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/accounts.dart';
import '../../data/models.dart';
import '../../services/cloud_accounts.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/progress_bar.dart';
import 'account_widgets.dart';
import 'homework_sheet.dart';
import 'important_info.dart';
import 'pairing_screens.dart';
import '../../l10n.dart';

/// One child's full record for a signed-in parent: important information,
/// progress, every activity's level, homework, and a shareable report.
class StudentRecordScreen extends StatelessWidget {
  final Map<String, dynamic> params;
  const StudentRecordScreen({super.key, this.params = const {}});

  String studentId(AppStore s) => (params['studentId'] as String?) ?? s.activeStudentId;
  String get parentId => (params['parentId'] as String?) ?? '';

  /// Plain-text progress report (for WhatsApp, email or a teacher).
  static String report(AppStore s, StudentAccount st) {
    final r = s.recordOf(st.id);
    final hw = s.homeworkFor(st.id);
    final total = AppData.allLetters.length;
    final lines = [
      t('studentRecord.hindimitraProgressReport'),
      t('studentRecord.studentId', {'name': st.name, 'id': st.id}),
      if (st.grade.isNotEmpty || st.school.isNotEmpty) [st.grade, st.school].where((x) => x.isNotEmpty).join(', '),
      t('studentRecord.parentsList', {'parents': s.parentsOf(st.id).map((p) => '${p.name} (${p.id})').join(', ')}),
      '',
      t('studentRecord.starsPoints', {'totalStars': r.totalStars, 'totalPoints': r.totalPoints}),
      t('studentRecord.lettersMasteredStarted', {'mastered': r.mastered, 'total': total, 'lettersStarted': r.lettersStarted}),
      t('studentRecord.streakDaysBestActive7', {'currentStreak': r.currentStreak, 'longestStreak': r.longestStreak, 'activeThisWeek': r.activeThisWeek}),
      if (r.averageAccuracy != null) t('studentRecord.writingAccuracy', {'averageAccuracy': r.averageAccuracy}),
      if (r.weakLetters.isNotEmpty) t('studentRecord.needsPractice', {'letters': r.weakLetters.map((id) => AppData.letterById(id)?.character ?? id).join(' ')}),
      '',
      t('studentRecord.activities'),
      for (final a in assignableActivities)
        if ((r.activityProgress[a.id] ?? 0) > 0) t('studentRecord.level', {'title': a.title, 'value': r.activityProgress[a.id], 'levelsCount': a.levels.length}),
      '',
      t('studentRecord.homeworkDoneOpen', {'value': hw.where((h) => h.done).length, 'value2': hw.where((h) => !h.done).length}),
      for (final h in hw) '  ${h.done ? '✓' : h.overdue ? '!' : '•'} ${h.title}${h.dueDate != null && !h.done ? ' (due ${shortDate(h.dueDate)})' : ''}',
      '',
      t('studentRecord.generated', {'value': shortDate(DateTime.now().toIso8601String())}),
    ];
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final st = s.studentById(studentId(s));
    if (st == null) return const Scaffold(body: SizedBox.shrink());
    final r = s.recordOf(st.id);
    final hw = s.homeworkFor(st.id);
    final total = AppData.allLetters.length;
    final started = assignableActivities.where((a) => (r.activityProgress[a.id] ?? 0) > 0).toList();
    final isActive = st.id == s.activeStudentId;
    // In the cloud for the signed-in parent: changes there go to the cloud too.
    final inCloud = st.remote || (s.parentById(parentId)?.cloudUid.isNotEmpty == true && CloudAccounts.user != null);
    // The signed-in parent can pair devices and invite parents for this child.
    final me = CloudAccounts.user;
    final manageCloud = me != null && !me.isAnonymous && s.parentById(parentId)?.cloudUid == me.uid;

    Future<bool> cloudStep(Future<void> Function() f) async {
      if (!inCloud) return true;
      try {
        await f();
        return true;
      } on CloudError catch (e) {
        if (context.mounted) await showInfoDialog(context, t('common.cloud'), e.message);
        return false;
      }
    }

    Future<void> unlink() async {
      final ok = await confirmDialog(context, title: t('studentRecord.unlink', {'name': st.name}),
          message: t('studentRecord.theirProgressStaysYouWill'),
          confirmLabel: t('studentRecord.unlink2'), destructive: true);
      if (!ok || !context.mounted) return;
      if (!await cloudStep(() => CloudAccounts.unlinkParent(st.id, parentId))) return;
      st.remote ? s.removeCloudCopy(st.id) : s.unlinkParent(st.id, parentId);
      if (context.mounted) Navigator.of(context).maybePop();
    }

    Future<void> remove() async {
      final ok = await confirmDialog(context, title: t('studentRecord.deleteFromThisDevice', {'name': st.name}),
          message: inCloud
              ? t('studentRecord.allOfSProgressInformation', {'name': st.name})
              : t('studentRecord.allOfSProgressInformation2', {'name': st.name}),
          confirmLabel: t('common.delete'), destructive: true);
      if (!ok || !context.mounted) return;
      if (!await cloudStep(() => CloudAccounts.deleteStudent(st.id, parentId))) return;
      s.removeStudent(st.id);
      if (context.mounted) Navigator.of(context).maybePop();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(bottom: false, child: Column(children: [
        HeaderBar(title: st.name, subtitle: st.id, onBack: () => Navigator.of(context).maybePop(),
            rightAction: SoftPill(icon: Icons.ios_share_rounded,
                onTap: () => SharePlus.instance.share(ShareParams(text: report(s, st), subject: t('studentRecord.hindimitra', {'name': st.name}))))),
        Expanded(child: screenScroll(maxWidth: 760, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ImportantInfoCard(studentId: st.id, unlocked: true),

          if (st.remote) ToyCard(
            margin: const EdgeInsets.only(bottom: Sp.md),
            color: AppColors.primary.withOpacity(0.06),
            child: Row(children: [
              Icon(Icons.devices_other_rounded, color: AppColors.primary), const SizedBox(width: Sp.sm),
              Expanded(child: Text(t('studentRecord.learnsOnAnotherDeviceThis', {'name': st.name}),
                  style: Fonts.body(13, color: AppColors.textSecondary))),
            ]),
          ),
          accountSection(t('common.homework'),
              action: st.remote ? null : SoftPill(icon: Icons.add_rounded, label: t('studentRecord.setHomework'),
                  onTap: () => showAssignHomework(context, studentId: st.id, parentId: parentId))),
          if (hw.isEmpty)
            ToyCard(child: Text(t('studentRecord.noHomeworkYet'), style: Fonts.body(14, color: AppColors.textSecondary)))
          else
            ToyCard(child: Column(children: [
              for (final h in hw) HomeworkTile(h, onDelete: () => s.removeHomework(h.id)),
            ])),

          if (manageCloud) ...[
            accountSection(t('studentRecord.devicesAndParents')),
            ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (st.devices.isEmpty)
                Text(t('studentRecord.noDevicePairedYetPair', {'name': st.name}),
                    style: Fonts.body(13, color: AppColors.textSecondary)),
              for (final e in st.devices.entries) InfoRow(
                icon: Icons.tablet_android_rounded,
                label: '${(e.value as Map)['name'] ?? 'Device'}',
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(shortDate((e.value as Map)['pairedAt'] as String?), style: Fonts.body(12, color: AppColors.textMuted)),
                  const SizedBox(width: Sp.sm),
                  SoftPill(icon: Icons.link_off_rounded, label: t('studentRecord.remove'), color: AppColors.error, onTap: () async {
                    final ok = await confirmDialog(context, title: t('studentRecord.removeThisDevice'),
                        message: t('studentRecord.itStopsSyncingSProgress', {'name': st.name}),
                        confirmLabel: t('studentRecord.remove'), destructive: true);
                    if (ok) await cloudStep(() => CloudAccounts.removeDevice(st.id, e.key));
                  }),
                ]),
              ),
              const SizedBox(height: Sp.sm),
              Wrap(spacing: Sp.sm, runSpacing: Sp.sm, children: [
                SoftPill(icon: Icons.add_link_rounded, label: t('studentRecord.pairADevice'),
                    onTap: () => showPairingCode(context, studentId: st.id, childName: st.name, kind: 'device')),
                SoftPill(icon: Icons.person_add_alt_1_rounded, label: t('studentRecord.inviteAnotherParent'),
                    onTap: () => showPairingCode(context, studentId: st.id, childName: st.name, kind: 'parent')),
              ]),
            ])),
          ],

          accountSection(t('common.progress')),
          ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (final (v, l) in [('${r.totalStars}', t('common.stars')), ('${r.totalPoints}', t('studentRecord.points')),
                  ('${r.currentStreak}', t('studentRecord.streak')), ('${r.daysPracticed}', t('studentRecord.days'))])
                Expanded(child: Column(children: [
                  Text(v, style: Fonts.display(22)),
                  Text(l, style: Fonts.body(12, w: FontWeight.w600, color: AppColors.textMuted)),
                ])),
            ]),
            const SizedBox(height: Sp.md),
            InfoRow(icon: Icons.translate_rounded, label: t('studentRecord.lettersMastered'), value: '${r.mastered}/$total'),
            HsProgressBar(progress: total == 0 ? 0 : r.mastered / total, height: 8, color: AppColors.success),
            InfoRow(icon: Icons.track_changes_rounded, label: t('studentRecord.writingAccuracy2'),
                value: r.averageAccuracy == null ? '' : '${r.averageAccuracy}%'),
            InfoRow(icon: Icons.calendar_today_rounded, label: t('studentRecord.activeThisWeek'), value: '${r.activeThisWeek}/7'),
            InfoRow(icon: Icons.emoji_events_rounded, label: t('studentRecord.bestStreak'), value: '${r.longestStreak}'),
            if (r.weakLetters.isNotEmpty) InfoRow(icon: Icons.healing_rounded, label: t('studentRecord.needsPractice'),
                trailing: Text(r.weakLetters.map((id) => AppData.letterById(id)?.character ?? id).join('  '),
                    style: Fonts.hindi(20, color: AppColors.error, height: 1.2))),
          ])),

          accountSection(t('studentRecord.activities2')),
          ToyCard(child: started.isEmpty
              ? Text(t('studentRecord.noLevelsFinishedYet'), style: Fonts.body(14, color: AppColors.textSecondary))
              : Column(children: [
                  for (final a in started) Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      SizedBox(width: 28, child: Icon(Icons.flag_rounded, size: 18, color: AppColors.primary)),
                      SizedBox(width: 150, child: Text(a.title, style: Fonts.body(14, w: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                      Expanded(child: HsProgressBar(progress: (r.activityProgress[a.id] ?? 0) / a.levels.length, height: 8)),
                      const SizedBox(width: Sp.sm),
                      Text('${r.activityProgress[a.id]}/${a.levels.length}', style: Fonts.body(13, w: FontWeight.w800)),
                    ]),
                  ),
                ])),

          accountSection(t('studentRecord.account')),
          Wrap(spacing: Sp.sm, runSpacing: Sp.sm, children: [
            SizedBox(width: 220, child: ResultButton(label: t('studentRecord.shareReport'), icon: Icons.ios_share_rounded,
                filled: false, onTap: () => SharePlus.instance.share(ShareParams(text: report(s, st), subject: t('studentRecord.hindimitra', {'name': st.name}))))),
            if (!isActive && !st.remote) SizedBox(width: 220, child: ResultButton(label: t('studentRecord.switchTo', {'name': st.name}),
                icon: Icons.swap_horiz_rounded, filled: false, onTap: () {
                  Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
                  s.switchStudent(st.id);
                })),
            SizedBox(width: 220, child: ResultButton(label: t('studentRecord.unlinkFromMe'), icon: Icons.link_off_rounded,
                filled: false, color: AppColors.error, onTap: unlink)),
            if (!isActive && !st.remote) SizedBox(width: 220, child: ResultButton(label: t('studentRecord.deleteLearner'),
                icon: Icons.delete_forever_rounded, filled: false, color: AppColors.error, onTap: remove)),
          ]),
          const SizedBox(height: Sp.xxl),
        ]))),
      ])),
    );
  }
}
