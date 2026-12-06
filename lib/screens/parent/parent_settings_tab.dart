import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/accounts.dart';
import '../../routes.dart';
import '../../services/cloud_accounts.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../accounts/account_widgets.dart';
import '../accounts/cloud_sign_in_screen.dart';
import '../accounts/pairing_screens.dart';
import '../accounts/pin_pad.dart';
import '../accounts/privacy_notice.dart';
import 'challenges_screen.dart';
import 'hub_widgets.dart';
import '../../l10n.dart';

/// Parent Hub settings: the parent's account, cloud backup, linking a
/// child by Student ID, and locking the hub.
class ParentSettingsTab extends StatefulWidget {
  const ParentSettingsTab({super.key});
  @override
  State<ParentSettingsTab> createState() => _ParentSettingsTabState();
}

class _ParentSettingsTabState extends State<ParentSettingsTab> {
  final idField = TextEditingController();
  String? linkError;

  @override
  void dispose() { idField.dispose(); super.dispose(); }

  void _linkById(String parentId) {
    final s = context.read<AppStore>();
    final id = AccountIds.normalize(idField.text, AccountIds.student);
    String? err;
    if (id == null) {
      err = t('parentSettingsTab.thatIsNotAValid');
    } else if (s.studentById(id) == null) {
      err = t('parentSettingsTab.noLearnerWithOnThis', {'id': id});
    } else if (s.studentById(id)!.parentIds.contains(parentId)) {
      err = t('parentSettingsTab.isAlreadyLinkedToYou', {'id': id});
    }
    setState(() => linkError = err);
    if (err != null) return;
    s.linkParent(id!, parentId);
    idField.clear();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('parentSettingsTab.linked', {'value': s.studentById(id)!.name}))));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final parentId = ParentHubScope.of(context).parentId;
    final p = s.parentById(parentId)!;
    final mine = s.childrenOf(parentId);
    final others = s.learners.where((st) => !st.parentIds.contains(parentId)).toList();
    return SafeArea(bottom: false, child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.xxl),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t('common.settings'), style: Fonts.display(26, height: 1.1)),
          const SizedBox(height: Sp.md),
          Container(
            padding: const EdgeInsets.all(Sp.lg),
            decoration: BoxDecoration(gradient: LinearGradient(colors: [AppColors.success, shade(AppColors.success, 0.12)]),
                borderRadius: BorderRadius.circular(Rad.xl2), boxShadow: softShadow(AppColors.success)),
            child: Row(children: [
              learnerAvatar(p.name, '', size: 56, ring: Colors.white),
              const SizedBox(width: Sp.md),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: Fonts.display(22, color: Colors.white)),
                Text(p.relationship, style: Fonts.body(14, w: FontWeight.w700, color: Colors.white.withOpacity(0.9))),
                const SizedBox(height: 6),
                IdChip(p.id, color: Colors.white),
              ])),
              SoftPill(icon: Icons.edit_rounded, color: Colors.white, onTap: () => openScreen(context, 'ParentSetup', {'parentId': p.id})),
            ]),
          ),
          HubSection(t('common.parentHub')),
          ToyCard(padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.xs), child: Column(children: [
            _Tile(icon: Icons.emoji_events_rounded, label: t('parentSettingsTab.challengesGoals'),
                onTap: () => pushHub(context, const ChallengesScreen())),
            _Tile(icon: Icons.password_rounded,
                label: p.askPin ? t('parentSettingsTab.changePin') : t('parentSettingsTab.setAPin'), onTap: () async {
              final pin = await createPin(context, title: t('parentSettingsTab.newPin'), parentId: p.id);
              if (pin != null && context.mounted) {
                s.updateParent(p.id, pin: pin);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('parentSettingsTab.pinChanged'))));
              }
            }),
            _Tile(icon: Icons.lock_rounded, label: t('parentSettingsTab.lockParentHub'),
                onTap: () => lockParentHub(context)),
            _Tile(icon: Icons.privacy_tip_rounded, label: t('privacy.title'),
                onTap: () => showPrivacyNotice(context)),
            if (p.cloudUid.isNotEmpty) _Tile(icon: Icons.delete_forever_rounded,
                label: t('parentSettingsTab.deleteAccountAndData'), onTap: () => _deleteParentAccount(context, s)),
          ])),
          HubSection(t('parentSettingsTab.parentsGuardians'), action: SoftPill(icon: Icons.person_add_alt_1_rounded,
              label: t('parentSettingsTab.addParent'), onTap: () => addAnotherParent(context, approvedBy: p))),
          ToyCard(padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.xs), child: Column(children: [
            for (final o in s.parents.where((x) => !x.contactOnly)) Padding(
              padding: const EdgeInsets.symmetric(vertical: Sp.sm),
              child: Row(children: [
                learnerAvatar(o.name, '', size: 40, ring: o.id == p.id ? AppColors.success : null),
                const SizedBox(width: Sp.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.name, style: Fonts.body(15, w: FontWeight.w800)),
                  Text(t('parentSettingsTab.children', {'relationship': o.relationship, 'value': s.childrenOf(o.id).length}),
                      style: Fonts.body(12.5, w: FontWeight.w600, color: AppColors.textSecondary)),
                ])),
                if (o.id == p.id) SoftPill(label: t('parentSettingsTab.you'), color: AppColors.success)
                else if (o.legacyPin) SoftPill(icon: Icons.info_outline_rounded, label: t('parentSettingsTab.oldPin'), color: AppColors.textSecondary),
              ]),
            ),
            Padding(padding: const EdgeInsets.only(bottom: Sp.sm), child: Text(
                t('parentSettingsTab.eachParentHasTheirOwn'),
                style: Fonts.body(12.5, w: FontWeight.w600, color: AppColors.textMuted))),
          ])),
          HubSection(t('common.cloudBackup')),
          CloudAccountCard(parentId: p.id),
          HubSection(t('parentSettingsTab.linkAChild')),
          ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('parentSettingsTab.enterTheStudentIdShown'),
                style: Fonts.body(13, color: AppColors.textSecondary)),
            const SizedBox(height: Sp.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: AccountField(controller: idField, label: t('parentSettingsTab.studentId'), hint: 'HMS-XXXX-XXXX', maxLength: 16)),
              const SizedBox(width: Sp.sm),
              Padding(padding: const EdgeInsets.only(top: 24), child: SizedBox(width: 110,
                  child: ResultButton(label: t('parentSettingsTab.link'), icon: Icons.link_rounded, onTap: () => _linkById(parentId)))),
            ]),
            if (linkError != null) Text(linkError!, style: Fonts.body(13, w: FontWeight.w700, color: AppColors.error)),
            if (p.cloudUid.isNotEmpty && CloudAccounts.user?.uid == p.cloudUid) Padding(
              padding: const EdgeInsets.only(top: Sp.sm),
              child: Align(alignment: Alignment.centerLeft, child: SoftPill(icon: Icons.mail_lock_rounded,
                  label: t('parentSettingsTab.joinWithAnInviteCode'), onTap: () => showJoinInvite(context, p.id))),
            ),
            if (others.isNotEmpty) ...[
              const SizedBox(height: Sp.sm),
              Text(t('parentSettingsTab.otherLearnersOnThisDevice'),
                  style: Fonts.body(13, w: FontWeight.w800, color: AppColors.textSecondary)),
              for (final o in others) Padding(
                padding: const EdgeInsets.only(top: Sp.sm),
                child: Row(children: [
                  learnerAvatar(o.name, o.avatar, size: 36), const SizedBox(width: Sp.sm),
                  Expanded(child: Text('${o.name}  ·  ${o.id}', style: Fonts.body(14, w: FontWeight.w700))),
                  SoftPill(icon: Icons.link_rounded, label: t('parentSettingsTab.link'), onTap: () => s.linkParent(o.id, parentId)),
                ]),
              ),
            ],
          ])),
          HubSection(t('parentSettingsTab.thisDevice')),
          ToyCard(child: Column(children: [
            InfoRow(icon: Icons.people_alt_rounded, label: t('parentSettingsTab.yourChildren'), value: '${mine.length}'),
            InfoRow(icon: Icons.school_rounded, label: t('parentSettingsTab.learnersOnDevice'), value: '${s.learners.length}'),
            InfoRow(icon: Icons.family_restroom_rounded, label: t('parentSettingsTab.parentAccounts'), value: '${s.parents.length}'),
          ])),
        ],
      ))),
    ));
  }
}

/// Deletes the signed-in parent's cloud account after a confirmation, then
/// clears this device's data.
Future<void> _deleteParentAccount(BuildContext context, AppStore s) async {
  final ok = await confirmDialog(context, title: t('parentSettingsTab.deleteAccountTitle'),
      message: t('parentSettingsTab.deleteAccountMessage'), confirmLabel: t('parentSettingsTab.deleteAccountConfirm'));
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await CloudAccounts.deleteAccount(s);
    await s.importSnapshot(const {}, uid: '');
    messenger.showSnackBar(SnackBar(content: Text(t('parentSettingsTab.accountDeleted'))));
  } on CloudError catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(t('parentSettingsTab.deleteFailed'))));
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Rad.md),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 13), child: Row(children: [
          Icon(icon, size: 22, color: AppColors.primaryDark),
          const SizedBox(width: Sp.md),
          Expanded(child: Text(label, style: Fonts.body(15, w: FontWeight.w700))),
          Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ])),
      );
}
