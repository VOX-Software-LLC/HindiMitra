import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../routes.dart';
import '../../services/cloud.dart';
import '../../services/cloud_accounts.dart';
import '../../services/sync_service.dart';
import '../../services/backup_service.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import 'account_widgets.dart';
import '../../l10n.dart';

/// Parent sign-in for cloud backup: Google, phone (SMS code) or email and
/// password. Pops with the signed-in [User].
class CloudSignInScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const CloudSignInScreen({super.key, this.params = const {}});
  @override
  State<CloudSignInScreen> createState() => _CloudSignInScreenState();
}

class _CloudSignInScreenState extends State<CloudSignInScreen> {
  String method = kPhoneSignInEnabled ? 'phone' : 'email'; // phone | email
  final phone = TextEditingController(text: '+91 '), code = TextEditingController(),
      email = TextEditingController(), password = TextEditingController();
  PhoneSignIn? pending;
  bool creating = false, busy = false;
  String? error;

  Future<void> _go(Future<User> Function() f) async {
    setState(() { busy = true; error = null; });
    try {
      final u = await f();
      if (mounted) Navigator.of(context).pop(u);
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _sendCode() async {
    setState(() { busy = true; error = null; });
    try {
      final p = await CloudAccounts.startPhoneSignIn(phone.text);
      if (mounted) setState(() => pending = p);
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget tab(String id, IconData icon, String label) => Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ResultButton(label: label, icon: icon, filled: method == id,
              onTap: busy ? null : () => setState(() { method = id; error = null; })),
        ));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(bottom: false, child: Column(children: [
        HeaderBar(title: t('cloudSignIn.parentSignIn'), subtitle: t('common.cloudBackup'),
            onBack: () => Navigator.of(context).maybePop()),
        Expanded(child: screenScroll(maxWidth: 480, child: !Cloud.ready
            ? ToyCard(child: Text(t('cloudSignIn.cloudBackupIsNotSet'),
                style: Fonts.body(15, color: AppColors.textSecondary)))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(t('cloudSignIn.signInToBackUp'),
                    textAlign: TextAlign.center, style: Fonts.body(15, color: AppColors.textSecondary, height: 1.4)),
                const SizedBox(height: Sp.lg),
                ResultButton(label: t('cloudSignIn.continueWithGoogle'), icon: Icons.account_circle_rounded,
                    filled: false, onTap: busy ? null : () => _go(CloudAccounts.signInWithGoogle)),
                Padding(padding: const EdgeInsets.symmetric(vertical: Sp.md), child: Row(children: [
                  Expanded(child: Divider(color: AppColors.border)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
                      child: Text(t('cloudSignIn.or'), style: Fonts.body(13, color: AppColors.textMuted))),
                  Expanded(child: Divider(color: AppColors.border)),
                ])),
                if (kPhoneSignInEnabled) Row(children: [
                  tab('phone', Icons.phone_rounded, t('cloudSignIn.phone')),
                  tab('email', Icons.mail_rounded, t('cloudSignIn.email')),
                ]),
                const SizedBox(height: Sp.lg),
                if (method == 'phone' && pending == null) ...[
                  AccountField(controller: phone, label: t('cloudSignIn.mobileNumberWithCountryCode'),
                      keyboard: TextInputType.phone, maxLength: 20),
                  ResultButton(label: t('cloudSignIn.sendCode'), icon: Icons.sms_rounded, onTap: busy ? null : _sendCode),
                ],
                if (method == 'phone' && pending != null) ...[
                  Text(t('cloudSignIn.enterThe6DigitCode', {'value': phone.text.trim()}),
                      style: Fonts.body(14, w: FontWeight.w700)),
                  const SizedBox(height: Sp.sm),
                  AccountField(controller: code, label: t('cloudSignIn.smsCode'), keyboard: TextInputType.number, maxLength: 6),
                  ResultButton(label: t('cloudSignIn.verify'), icon: Icons.check_rounded,
                      onTap: busy ? null : () => _go(() => pending!.confirm(code.text))),
                  TextButton(onPressed: busy ? null : () => setState(() { pending = null; code.clear(); }),
                      child: Text(t('cloudSignIn.changeNumber'), style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary))),
                ],
                if (method == 'email') ...[
                  AccountField(controller: email, label: t('cloudSignIn.email'), keyboard: TextInputType.emailAddress, maxLength: 80),
                  AccountField(controller: password, label: t('cloudSignIn.password'), obscure: true, maxLength: 64,
                      hint: creating ? t('cloudSignIn.atLeast6Characters') : null),
                  ResultButton(label: creating ? t('cloudSignIn.createAccount') : t('cloudSignIn.signIn'),
                      icon: Icons.login_rounded,
                      onTap: busy ? null : () => _go(() => CloudAccounts.signInWithEmail(email.text, password.text, create: creating))),
                  TextButton(onPressed: busy ? null : () => setState(() { creating = !creating; error = null; }),
                      child: Text(creating ? t('cloudSignIn.iAlreadyHaveAnAccount') : t('cloudSignIn.newHereCreateAnAccount'),
                          style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary))),
                ],
                if (busy) const Padding(padding: EdgeInsets.only(top: Sp.md), child: Center(child: CircularProgressIndicator())),
                if (error != null) Padding(padding: const EdgeInsets.only(top: Sp.md),
                    child: Text(error!, textAlign: TextAlign.center, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.error))),
                const SizedBox(height: Sp.lg),
                Text(t('cloudSignIn.onlyParentsSignInChildren'),
                    textAlign: TextAlign.center, style: Fonts.body(12, color: AppColors.textMuted)),
                const SizedBox(height: Sp.xxl),
              ]))),
      ])),
    );
  }
}

/// Cloud backup status for a parent (in the parent hub): sign in, back up
/// now, last backup time, sign out.
class CloudAccountCard extends StatefulWidget {
  final String parentId;
  const CloudAccountCard({super.key, required this.parentId});
  @override
  State<CloudAccountCard> createState() => _CloudAccountCardState();
}

class _CloudAccountCardState extends State<CloudAccountCard> {
  bool busy = false;

  Future<void> _work(Future<String> Function() f) async {
    setState(() => busy = true);
    try {
      final msg = await f();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } on CloudError catch (e) {
      if (mounted) showInfoDialog(context, t('common.cloudBackup'), e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _signIn(String parentId) async {
    final u = await openScreen<User>(context, 'CloudSignIn');
    if (u == null || !mounted) return;
    final s = context.read<AppStore>();
    await _work(() async {
      await CloudAccounts.connectParent(s, parentId);
      return t('cloudSignIn.signedInAndBackedUp');
    });
  }

  // Firebase restores a saved sign-in shortly after launch: follow it.
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: CloudAccounts.changes, initialData: CloudAccounts.user, builder: (_, __) => _card(context));

  Widget _card(BuildContext context) {
    final s = context.watch<AppStore>();
    final pa = s.parentById(widget.parentId) ?? s.parents.where((p) => p.cloudUid.isNotEmpty).firstOrNull;
    if (pa == null) return const SizedBox.shrink();
    final u = CloudAccounts.user;
    final signedIn = Cloud.ready && pa.cloudUid.isNotEmpty && u?.uid == pa.cloudUid;
    final who = u == null ? '' : [u.displayName, u.email, u.phoneNumber].whereType<String>().where((x) => x.isNotEmpty).join(' · ');

    return ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(signedIn ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
            color: signedIn ? AppColors.success : AppColors.textMuted),
        const SizedBox(width: Sp.sm),
        Expanded(child: Text(signedIn ? t('cloudSignIn.backedUpToTheCloud') : t('cloudSignIn.notBackedUp'),
            style: Fonts.display(17))),
        if (busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
      ]),
      const SizedBox(height: Sp.xs),
      if (!Cloud.ready)
        Text(t('cloudSignIn.cloudBackupIsNotSet2'),
            style: Fonts.body(13, color: AppColors.textSecondary))
      else if (!signedIn) ...[
        Text(pa.cloudUid.isNotEmpty
                ? t('cloudSignIn.youWereSignedOutSign')
                : t('cloudSignIn.progressIsOnlyOnThis'),
            style: Fonts.body(13, color: AppColors.textSecondary)),
        const SizedBox(height: Sp.md),
        ResultButton(label: t('cloudSignIn.signInToBackUp2'), icon: Icons.cloud_upload_rounded,
            onTap: busy ? null : () => _signIn(pa.id)),
      ] else ...[
        if (who.isNotEmpty) InfoRow(icon: Icons.account_circle_rounded, label: t('cloudSignIn.account'), value: who),
        ValueListenableBuilder<SyncStatus>(valueListenable: SyncService.status, builder: (_, st, __) {
          final at = st.lastSync == null ? '' : ' · ${_time(st.lastSync!.toUtc().toIso8601String())}';
          final (icon, color, text) = switch (st.state) {
            SyncState.synced => (Icons.check_circle_rounded, AppColors.success, t('cloudSignIn.upToDate', {'at': at})),
            SyncState.syncing => (Icons.sync_rounded, AppColors.primary, t('cloudSignIn.syncing')),
            SyncState.offline => (Icons.cloud_off_rounded, AppColors.textMuted,
                t('cloudSignIn.offlineUploadsWhenBackOnline')),
            SyncState.error => (Icons.error_outline_rounded, AppColors.error, st.message ?? t('cloudSignIn.syncProblem')),
            SyncState.off => (Icons.sync_disabled_rounded, AppColors.textMuted, t('cloudSignIn.notSyncing')),
          };
          return InfoRow(icon: Icons.sync_rounded, label: t('cloudSignIn.autoSync'), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: color), const SizedBox(width: 4),
            Text(text, style: Fonts.body(13, w: FontWeight.w700, color: color)),
          ]));
        }),
        ValueListenableBuilder<BackupStatus>(valueListenable: BackupService.status, builder: (_, b, __) {
          final at = b.lastBackup?.toUtc().toIso8601String() ?? pa.lastBackupAt;
          return InfoRow(icon: Icons.history_rounded, label: t('cloudSignIn.lastFullBackup'),
              value: b.busy ? t('cloudSignIn.syncing') : b.error ?? (at == null ? '' : '${shortDate(at)} ${_time(at)}'));
        }),
        const SizedBox(height: Sp.sm),
        Row(children: [
          Expanded(child: ResultButton(label: t('cloudSignIn.backUpNow'), icon: Icons.cloud_sync_rounded,
              onTap: busy ? null : () => _work(() async {
                final n = await CloudAccounts.backup(s, pa.id);
                await SyncService.syncNow();
                await BackupService.backupNow(force: true);
                return tn('cloudSignIn.backedUp', n);
              }))),
          const SizedBox(width: Sp.sm),
          Expanded(child: ResultButton(label: t('cloudSignIn.signOut'), icon: Icons.logout_rounded, filled: false,
              onTap: busy ? null : () async {
                final ok = await confirmDialog(context, title: t('cloudSignIn.signOutOfTheCloud'),
                    message: t('cloudSignIn.everythingStaysOnThisDevice'),
                    confirmLabel: t('cloudSignIn.signOut'));
                if (!ok) return;
                // Back up once more first; the parent stays linked to the
                // account, so signing in again carries on where it left off.
                await BackupService.backupNow();
                await CloudAccounts.signOut();
              })),
        ]),
      ],
    ]));
  }

  static String _time(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
