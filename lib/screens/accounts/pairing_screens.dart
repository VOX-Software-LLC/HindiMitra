import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/cloud.dart';
import '../../services/cloud_accounts.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import 'account_widgets.dart';
import '../../l10n.dart';

String _defaultDeviceName() {
  if (kIsWeb) return t('pairingScreens.webBrowser');
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => t('pairingScreens.androidDevice'),
    TargetPlatform.iOS => t('pairingScreens.iphoneIpad'),
    TargetPlatform.windows => t('pairingScreens.windowsPc'),
    TargetPlatform.macOS => t('pairingScreens.mac'),
    _ => t('pairingScreens.device'),
  };
}

/// A child's own device joins their record with a pairing code from a
/// parent: no account or password, and their progress syncs from then on.
class PairDeviceScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const PairDeviceScreen({super.key, this.params = const {}});
  @override
  State<PairDeviceScreen> createState() => _PairDeviceScreenState();
}

class _PairDeviceScreenState extends State<PairDeviceScreen> {
  final code = TextEditingController(), name = TextEditingController(text: _defaultDeviceName());
  bool busy = false;
  String? error;

  Future<void> _join() async {
    setState(() { busy = true; error = null; });
    final s = context.read<AppStore>();
    try {
      await CloudAccounts.joinAsDevice(s, code.text, name.text.trim().isEmpty ? _defaultDeviceName() : name.text.trim());
      if (!mounted) return;
      final who = s.userName;
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t('pairingScreens.pairedWelcomeBack', {'who': who}))));
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(bottom: false, child: Column(children: [
          HeaderBar(title: t('pairingScreens.joinWithACode'), subtitle: t('pairingScreens.pairThisDevice'),
              onBack: () => Navigator.of(context).maybePop()),
          Expanded(child: screenScroll(maxWidth: 480, child: !Cloud.ready
              ? ToyCard(child: Text(t('pairingScreens.pairingNeedsTheCloudWhich'),
                  style: Fonts.body(15, color: AppColors.textSecondary)))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('🔗', textAlign: TextAlign.center, style: TextStyle(fontSize: 48)),
                  const SizedBox(height: Sp.sm),
                  Text(t('pairingScreens.askYourParentToOpen'),
                      textAlign: TextAlign.center, style: Fonts.body(15, color: AppColors.textSecondary, height: 1.4)),
                  const SizedBox(height: Sp.lg),
                  AccountField(controller: code, label: t('pairingScreens.pairingCode'), hint: 'K7M2-9XQD', maxLength: 12,
                      onSubmitted: (_) => busy ? null : _join()),
                  AccountField(controller: name, label: t('pairingScreens.nameThisDevice'),
                      hint: t('pairingScreens.eGAaravSTablet'), maxLength: 30),
                  ResultButton(label: t('pairingScreens.join'), icon: Icons.link_rounded, onTap: busy ? null : _join),
                  if (busy) const Padding(padding: EdgeInsets.only(top: Sp.md), child: Center(child: CircularProgressIndicator())),
                  if (error != null) Padding(padding: const EdgeInsets.only(top: Sp.md),
                      child: Text(error!, textAlign: TextAlign.center, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.error))),
                  const SizedBox(height: Sp.lg),
                  Text(t('pairingScreens.parentsSetUpTheApp'),
                      textAlign: TextAlign.center, style: Fonts.body(12, color: AppColors.textMuted)),
                ]))),
        ])),
      );
}

/// Shows a fresh one-time code for [studentId] (`device` to pair a child's
/// device, `parent` to invite another parent), counts down to its expiry
/// and says when it has been used.
Future<void> showPairingCode(BuildContext context, {required String studentId, required String childName, required String kind}) async {
  (String, DateTime) created;
  try {
    created = await CloudAccounts.createCode(studentId, kind);
  } on CloudError catch (e) {
    if (context.mounted) showInfoDialog(context, t('common.cloud'), e.message);
    return;
  }
  if (!context.mounted) return;
  final (code, expires) = created;
  var used = false;
  await showDialog<void>(context: context, barrierDismissible: false, builder: (ctx) {
    Timer? tick;
    StreamSubscription<bool>? sub;
    return StatefulBuilder(builder: (ctx, set) {
      tick ??= Timer.periodic(const Duration(seconds: 1), (_) { if (ctx.mounted) set(() {}); });
      sub ??= CloudAccounts.codeUsed(code).listen((_) { if (ctx.mounted) set(() => used = true); });
      final left = expires.difference(DateTime.now());
      final expired = left.isNegative;
      void close() { tick?.cancel(); sub?.cancel(); Navigator.of(ctx).pop(); }
      final device = kind == 'device';
      return AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rad.xl)),
        title: Text(device ? t('pairingScreens.pairSDevice', {'childName': childName}) : t('pairingScreens.inviteAnotherParent'),
            style: Fonts.display(20)),
        content: SizedBox(width: 340, child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (used) ...[
            Icon(Icons.check_circle_rounded, size: 56, color: AppColors.success),
            const SizedBox(height: Sp.sm),
            Text(device ? t('pairingScreens.pairedSProgressNowSyncs', {'childName': childName})
                    : t('pairingScreens.joinedTheyCanNowFollow', {'childName': childName}),
                textAlign: TextAlign.center, style: Fonts.body(15, w: FontWeight.w700)),
          ] else ...[
            Text(device
                    ? t('pairingScreens.onSDeviceOpenHindimitra', {'childName': childName})
                    : t('pairingScreens.theOtherParentSignsIn'),
                textAlign: TextAlign.center, style: Fonts.body(14, color: AppColors.textSecondary)),
            const SizedBox(height: Sp.md),
            SelectableText(code, style: TextStyle(fontFamily: 'monospace', fontSize: 34, fontWeight: FontWeight.w800,
                letterSpacing: 4, color: expired ? AppColors.textMuted : AppColors.primaryDark)),
            const SizedBox(height: Sp.sm),
            Text(expired ? t('pairingScreens.thisCodeHasExpired')
                    : t('pairingScreens.worksOnceExpiresIn', {'time': '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'}),
                style: Fonts.body(13, w: FontWeight.w700, color: expired ? AppColors.error : AppColors.textMuted)),
            if (!expired) const Padding(padding: EdgeInsets.only(top: Sp.md), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))),
          ],
        ])),
        actions: [
          TextButton(onPressed: () {
            if (!used) CloudAccounts.cancelCode(code);
            close();
          }, child: Text(used ? t('common.done') : t('common.cancel'),
              style: Fonts.body(15, w: FontWeight.w800, color: AppColors.primary))),
        ],
      );
    });
  });
}

/// The signed-in parent types an invite code from another parent.
Future<void> showJoinInvite(BuildContext context, String parentId) {
  final code = TextEditingController();
  String? error;
  var busy = false;
  return showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
    Future<void> join() async {
      set(() { busy = true; error = null; });
      final s = context.read<AppStore>();
      try {
        await CloudAccounts.joinAsParent(s, code.text, parentId);
        if (ctx.mounted) Navigator.of(ctx).pop();
        if (context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t('pairingScreens.joinedTheChildAppearsIn'))));
        }
      } on CloudError catch (e) {
        set(() { error = e.message; busy = false; });
      }
    }
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rad.xl)),
      title: Text(t('pairingScreens.joinWithAnInviteCode'), style: Fonts.display(20)),
      content: SizedBox(width: 320, child: Column(mainAxisSize: MainAxisSize.min, children: [
        AccountField(controller: code, label: t('pairingScreens.inviteCodeFromTheOther'),
            hint: 'K7M2-9XQD', maxLength: 12, onSubmitted: (_) => busy ? null : join()),
        if (busy) const CircularProgressIndicator(),
        if (error != null) Text(error!, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.error)),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t('common.cancel'), style: Fonts.body(15, w: FontWeight.w800, color: AppColors.textSecondary))),
        TextButton(onPressed: busy ? null : join,
            child: Text(t('pairingScreens.join'), style: Fonts.body(15, w: FontWeight.w800, color: AppColors.primary))),
      ],
    );
  }));
}
