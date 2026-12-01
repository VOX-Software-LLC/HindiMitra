import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/accounts.dart';
import '../../routes.dart';
import '../../services/backup_service.dart';
import '../../services/cloud.dart';
import '../../services/cloud_accounts.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import 'account_widgets.dart';
import 'pin_pad.dart';
import '../../l10n.dart';

/// Shows [child] (the app) only once a parent account is set up on this
/// device: signed in with an email and an SMS-verified phone on the same
/// account, and the device's data belongs to that account. A child's own
/// device paired with a parent's code also gets in. Without the cloud
/// (Firebase failed to start) the app works offline as before.
class AccountGate extends StatelessWidget {
  final Widget child;
  const AccountGate({super.key, required this.child});

  static bool passes(AppStore s, User? u) {
    if (u != null && u.isAnonymous) return s.learners.any((k) => k.paired);
    return CloudAccounts.isComplete(u) && s.accountUid == u!.uid &&
        s.parents.any((p) => p.cloudUid == u.uid && !p.contactOnly);
  }

  @override
  Widget build(BuildContext context) {
    if (!Cloud.ready) return child;
    return StreamBuilder<User?>(
      stream: Cloud.auth.userChanges(), initialData: Cloud.auth.currentUser,
      builder: (context, snap) {
        // Rebuild when the account or the parents' links change, not on every store change.
        context.select<AppStore, String>((s) =>
            '${s.accountUid}|${s.parents.map((p) => p.cloudUid).join(',')}|${s.learners.where((k) => k.paired).length}');
        final u = Cloud.auth.currentUser;
        return passes(context.read<AppStore>(), u) ? child : AccountGateScreen(user: u);
      },
    );
  }
}

class AccountGateScreen extends StatefulWidget {
  final User? user;
  const AccountGateScreen({super.key, this.user});
  @override
  State<AccountGateScreen> createState() => _AccountGateScreenState();
}

enum _Step { signIn, addEmail, addPhone, setUp }

class _AccountGateScreenState extends State<AccountGateScreen> {
  static List<String> get _relations => [t('parentSetup.mother'), t('parentSetup.father'), t('parentSetup.guardian'),
      t('parentSetup.grandparent'), t('parentSetup.teacher')];

  final email = TextEditingController(), password = TextEditingController(), password2 = TextEditingController(),
      phone = TextEditingController(text: '+91 '), code = TextEditingController(), name = TextEditingController();
  /// signIn: 'signIn' | 'create' | 'phone'.
  String mode = 'create';
  String relationship = t('parentSetup.mother');
  PhoneSignIn? pending;
  bool busy = false;
  String? error, notice;

  // Setting up the device for the account.
  String? _checkedUid;
  bool checking = false;
  BackupInfo? backupFound;
  CloudParent? cloudProfile;

  _Step get step {
    final u = widget.user;
    if (u == null || u.isAnonymous) return _Step.signIn;
    if ((u.email ?? '').isEmpty) return _Step.addEmail;
    if ((u.phoneNumber ?? '').isEmpty) return _Step.addPhone;
    return _Step.setUp;
  }

  @override
  void initState() {
    super.initState();
    _afterUserChange();
  }

  @override
  void didUpdateWidget(AccountGateScreen old) {
    super.didUpdateWidget(old);
    if (old.user?.uid != widget.user?.uid || old.user?.phoneNumber != widget.user?.phoneNumber ||
        old.user?.email != widget.user?.email) {
      pending = null;
      code.clear();
      error = null;
      _afterUserChange();
    }
  }

  void _afterUserChange() {
    final u = widget.user;
    if (u != null && name.text.trim().isEmpty) name.text = u.displayName ?? '';
    if (step == _Step.setUp && _checkedUid != u!.uid) {
      _checkedUid = u.uid;
      WidgetsBinding.instance.addPostFrameCallback((_) => _setUpDevice(u));
    }
  }

  Future<void> _work(Future<void> Function() f) async {
    setState(() { busy = true; error = null; notice = null; });
    try {
      await f();
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ── Sign in / create ────────────────────────────────────────────────────

  static final _emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _emailSubmit() async {
    final mail = email.text.trim();
    if (!_emailOk.hasMatch(mail)) return setState(() => error = t('parentSetup.thatEmailDoesNotLook'));
    if (mode == 'create' || step == _Step.addEmail) {
      if (password.text.length < 8) return setState(() => error = t('accountGate.passwordTooShort'));
      if (password.text != password2.text) return setState(() => error = t('accountGate.passwordsDoNotMatch'));
    }
    await _work(() async {
      if (step == _Step.addEmail) {
        await CloudAccounts.linkEmail(mail, password.text);
      } else if (mode == 'create') {
        await CloudAccounts.createAccount(mail, password.text);
      } else {
        await CloudAccounts.signInWithEmail(mail, password.text);
      }
    });
  }

  Future<void> _forgotPassword() async {
    final mail = email.text.trim();
    if (!_emailOk.hasMatch(mail)) return setState(() => error = t('accountGate.enterYourEmailFirst'));
    await _work(() async {
      await CloudAccounts.sendPasswordReset(mail);
      if (mounted) setState(() => notice = t('accountGate.resetLinkSent', {'email': mail}));
    });
  }

  Future<void> _sendCode() async {
    if (phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      return setState(() => error = t('parentSetup.thatPhoneNumberLooksToo'));
    }
    await _work(() async {
      final p = step == _Step.addPhone
          ? await CloudAccounts.startPhoneLink(phone.text)
          : await CloudAccounts.startPhoneSignIn(phone.text);
      if (mounted) setState(() => pending = p);
    });
  }

  Future<void> _verifyCode() async {
    if (code.text.trim().length != 6) return setState(() => error = t('cloudAccounts.thatCodeIsNotRight2'));
    await _work(() async { await pending!.confirm(code.text); });
  }

  Future<void> _useAnotherAccount() async {
    await CloudAccounts.signOut();
    if (mounted) setState(() { pending = null; error = null; notice = null; mode = 'signIn'; });
  }

  // ── Setting up this device for the account ──────────────────────────────

  /// Restores the account's backup, keeps this device's data for it, or asks
  /// which, then makes sure a parent on this device is linked to it.
  Future<void> _setUpDevice(User u) async {
    final s = context.read<AppStore>();
    setState(() { checking = true; error = null; backupFound = null; cloudProfile = null; });
    try {
      // Same account as before (signed out and in again): its data is already here.
      if (s.accountUid == u.uid && _linkedParent(s, u) != null) return;
      final info = await BackupService.fetchInfo(u.uid);
      if (!mounted) return;
      final otherAccount = s.accountUid.isNotEmpty && s.accountUid != u.uid;
      if (info != null) {
        if (otherAccount || !s.hasLocalData) {
          await BackupService.restore(s, u.uid);
          await _finish(s, u);
          return;
        }
        setState(() => backupFound = info);
        return;
      }
      // No backup yet: another account's data does not stay on this device.
      if (otherAccount) await s.importSnapshot(const {}, uid: '');
      await _linkOrAskProfile(s, u);
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  ParentAccount? _linkedParent(AppStore s, User u) =>
      s.parents.where((p) => p.cloudUid == u.uid && !p.contactOnly).firstOrNull;

  Future<void> _linkOrAskProfile(AppStore s, User u) async {
    if (_linkedParent(s, u) != null) return _finish(s, u);
    final cp = await CloudAccounts.fetchParent();
    if (mounted) setState(() => cloudProfile = (cp != null && cp.parentId.isNotEmpty) ? cp : null);
  }

  Future<void> _restoreChosen(bool restore) async {
    final u = widget.user!;
    final s = context.read<AppStore>();
    await _work(() async {
      if (restore) {
        await BackupService.restore(s, u.uid);
        await _finish(s, u);
      } else {
        setState(() => backupFound = null);
        await _linkOrAskProfile(s, u);
      }
    });
  }

  /// The account owns this device's data from now on; a full backup follows.
  Future<void> _finish(AppStore s, User u) async {
    final p = _linkedParent(s, u);
    if (p != null) s.updateParent(p.id, phone: u.phoneNumber ?? p.phone, email: u.email ?? p.email);
    s.setAccountUid(u.uid);
    await CloudAccounts.saveAccountProfile();
    BackupService.backupNow(force: true);
  }

  /// The parent this account belonged to on another device: same Parent ID,
  /// with a new PIN for this device.
  Future<void> _continueAsCloudParent() async {
    final u = widget.user!;
    final cp = cloudProfile!;
    final s = context.read<AppStore>();
    final pin = await createPin(context, title: t('parentSetup.chooseAPinForThis'), parentId: cp.parentId);
    if (pin == null || !mounted) return;
    await _work(() async {
      final p = s.restoreParent(id: cp.parentId, uid: u.uid, name: cp.name, pin: pin, relationship: cp.relationship,
          phone: u.phoneNumber ?? cp.phone, email: u.email ?? cp.email);
      if (s.recordOf(s.activeStudentId).onboarded) s.linkParent(s.activeStudentId, p.id);
      await _connect(s, u, p.id);
    });
  }

  /// A parent already on this device (set up before accounts) is this account.
  Future<void> _continueAsLocalParent(ParentAccount p) async {
    if (!await verifyParentPin(context, p) || !mounted) return;
    final u = widget.user!;
    final s = context.read<AppStore>();
    await _work(() => _connect(s, u, p.id));
  }

  Future<void> _createProfile() async {
    if (name.text.trim().isEmpty) return setState(() => error = t('parentSetup.pleaseEnterYourName'));
    final u = widget.user!;
    final s = context.read<AppStore>();
    final pin = await createPin(context);
    if (pin == null || !mounted) return;
    await _work(() async {
      final p = s.createParent(name: name.text, pin: pin, relationship: relationship,
          phone: u.phoneNumber ?? '', email: u.email ?? '');
      if (s.recordOf(s.activeStudentId).onboarded) s.linkParent(s.activeStudentId, p.id);
      await _connect(s, u, p.id);
    });
  }

  /// Links parent [id] to the account (it may get a new Parent ID if its ID
  /// is taken) and backs up their children, then opens the app.
  Future<void> _connect(AppStore s, User u, String id) async {
    s.updateParent(id, phone: u.phoneNumber ?? '', email: u.email ?? '');
    s.setParentCloud(id, u.uid);
    try {
      await CloudAccounts.connectParent(s, id);
    } on CloudError catch (e) {
      // The parent is linked either way; the backup is retried automatically.
      if (mounted) await showInfoDialog(context, t('common.cloudBackup'), e.message);
    }
    await _finish(s, u);
  }

  // ── UI ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (step) {
      _Step.signIn => mode == 'create'
          ? (t('accountGate.createYourParentAccount'), t('accountGate.createIntro'))
          : (t('accountGate.welcomeBack'), t('accountGate.signInIntro')),
      _Step.addEmail => (t('accountGate.addYourEmail'), t('accountGate.addEmailIntro')),
      _Step.addPhone => (t('accountGate.verifyYourMobile'), t('accountGate.verifyMobileIntro')),
      _Step.setUp => (t('accountGate.almostDone'), t('accountGate.setUpIntro')),
    };
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: screenScroll(maxWidth: 480, padding: const EdgeInsets.fromLTRB(Sp.md, Sp.lg, Sp.md, Sp.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _brand(),
        const SizedBox(height: Sp.lg),
        _progress(),
        const SizedBox(height: Sp.md),
        Text(title, textAlign: TextAlign.center, style: Fonts.display(26, height: 1.15)),
        const SizedBox(height: 4),
        Text(subtitle, textAlign: TextAlign.center,
            style: Fonts.body(14, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: Sp.lg),
        ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...switch (step) {
            _Step.signIn => _signInStep(),
            _Step.addEmail => _addEmailStep(),
            _Step.addPhone => _phoneFields(),
            _Step.setUp => _setUpStep(),
          },
          if (busy) const Padding(padding: EdgeInsets.only(top: Sp.md), child: Center(child: CircularProgressIndicator())),
          if (notice != null) Padding(padding: const EdgeInsets.only(top: Sp.md),
              child: Text(notice!, textAlign: TextAlign.center,
                  style: Fonts.body(14, w: FontWeight.w700, color: AppColors.success))),
          if (error != null) Padding(padding: const EdgeInsets.only(top: Sp.md),
              child: Text(error!, textAlign: TextAlign.center,
                  style: Fonts.body(14, w: FontWeight.w700, color: AppColors.error))),
        ])),
        const SizedBox(height: Sp.md),
        if (step == _Step.signIn)
          TextButton.icon(
            onPressed: busy ? null : () => openScreen(context, 'PairDevice'),
            icon: Icon(Icons.link_rounded, color: AppColors.primaryDark),
            label: Text(t('accountGate.childDeviceJoin'),
                style: Fonts.body(14, w: FontWeight.w800, color: AppColors.primaryDark)),
          )
        else
          TextButton(onPressed: busy ? null : _useAnotherAccount,
              child: Text(t('accountGate.useAnotherAccount', {'account': widget.user?.email ?? widget.user?.phoneNumber ?? ''}),
                  textAlign: TextAlign.center, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary))),
        const SizedBox(height: Sp.sm),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Flexible(child: Text(t('accountGate.privacyNote'), textAlign: TextAlign.center,
              style: Fonts.body(12, color: AppColors.textMuted))),
        ]),
      ]))),
    );
  }

  Widget _brand() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 48, height: 48, alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16),
                boxShadow: toyShadow(AppColors.primaryDark, 3)),
            child: const Text('🦜', style: TextStyle(fontSize: 26))),
        const SizedBox(width: Sp.sm + 2),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('common.hindimitra'), style: Fonts.display(26, height: 1.05)),
          Text(t('persona.hindiiMitra'), style: Fonts.hindi(15, color: AppColors.textSecondary, height: 1.2)),
        ]),
      ]);

  /// Account → mobile → done, as three dots with labels.
  Widget _progress() {
    final at = switch (step) { _Step.signIn || _Step.addEmail => 0, _Step.addPhone => 1, _Step.setUp => 2 };
    final labels = [t('accountGate.stepAccount'), t('accountGate.stepMobile'), t('accountGate.stepFinish')];
    return Row(children: [
      for (int i = 0; i < 3; i++) ...[
        if (i > 0) Expanded(child: Container(height: 2, color: i <= at ? AppColors.primary : AppColors.border)),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 26, height: 26, alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle,
                  color: i < at ? AppColors.success : i == at ? AppColors.primary : AppColors.surface,
                  border: Border.all(color: i <= at ? Colors.transparent : AppColors.border, width: 2)),
              child: i < at ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : Text('${i + 1}', style: Fonts.body(12, w: FontWeight.w800,
                      color: i == at ? Colors.white : AppColors.textMuted))),
          const SizedBox(height: 2),
          Text(labels[i], style: Fonts.body(11, w: FontWeight.w800,
              color: i == at ? AppColors.primaryDark : AppColors.textMuted)),
        ]),
      ],
    ]);
  }

  Widget _tab(String id, String label) => Expanded(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ResultButton(label: label, icon: id == 'create' ? Icons.person_add_alt_1_rounded : Icons.login_rounded,
            filled: mode == id, onTap: busy ? null : () => setState(() { mode = id; error = null; notice = null; pending = null; })),
      ));

  Widget _divider() => Padding(padding: const EdgeInsets.symmetric(vertical: Sp.md), child: Row(children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
            child: Text(t('cloudSignIn.or'), style: Fonts.body(13, color: AppColors.textMuted))),
        Expanded(child: Divider(color: AppColors.border)),
      ]));

  Widget _link(String label, VoidCallback onTap) => TextButton(onPressed: busy ? null : onTap,
      child: Text(label, textAlign: TextAlign.center, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary)));

  List<Widget> _signInStep() {
    if (mode == 'phone') {
      return [
        ..._phoneFields(),
        _link(t('accountGate.useEmailInstead'), () => setState(() { mode = 'signIn'; pending = null; error = null; })),
      ];
    }
    final creating = mode == 'create';
    return [
      Row(children: [_tab('create', t('accountGate.newAccount')), _tab('signIn', t('cloudSignIn.signIn'))]),
      const SizedBox(height: Sp.lg),
      ..._emailFields(confirm: creating),
      ResultButton(label: creating ? t('cloudSignIn.createAccount') : t('cloudSignIn.signIn'),
          icon: creating ? Icons.arrow_forward_rounded : Icons.login_rounded, onTap: busy ? null : _emailSubmit),
      if (!creating) _link(t('accountGate.forgotPassword'), _forgotPassword),
      _divider(),
      ResultButton(label: t('accountGate.signInWithMobile'), icon: Icons.phone_rounded, filled: false,
          onTap: busy ? null : () => setState(() { mode = 'phone'; error = null; notice = null; })),
      const SizedBox(height: Sp.sm),
      ResultButton(label: t('cloudSignIn.continueWithGoogle'), icon: Icons.account_circle_rounded, filled: false,
          onTap: busy ? null : () => _work(() async { await CloudAccounts.signInWithGoogle(); })),
    ];
  }

  List<Widget> _emailFields({required bool confirm}) => [
        AccountField(controller: email, label: t('cloudSignIn.email'), keyboard: TextInputType.emailAddress, maxLength: 80),
        AccountField(controller: password, label: t('cloudSignIn.password'), obscure: true, maxLength: 64,
            hint: confirm ? t('accountGate.atLeast8Characters') : null,
            onSubmitted: confirm ? null : (_) => _emailSubmit()),
        if (confirm) AccountField(controller: password2, label: t('accountGate.confirmPassword'), obscure: true,
            maxLength: 64, onSubmitted: (_) => _emailSubmit()),
      ];

  List<Widget> _addEmailStep() => [
        InfoRow(icon: Icons.phone_iphone_rounded, label: t('accountGate.mobileVerified'), value: widget.user?.phoneNumber ?? ''),
        const SizedBox(height: Sp.md),
        ..._emailFields(confirm: true),
        ResultButton(label: t('accountGate.addEmail'), icon: Icons.mail_rounded, onTap: busy ? null : _emailSubmit),
      ];

  List<Widget> _phoneFields() => [
        if (step == _Step.addPhone && (widget.user?.email ?? '').isNotEmpty) ...[
          InfoRow(icon: Icons.mail_rounded, label: t('cloudSignIn.email'), value: widget.user!.email!),
          if (!(widget.user!.emailVerified)) Padding(
            padding: const EdgeInsets.only(bottom: Sp.sm),
            child: Text(t('accountGate.verificationEmailSent'),
                style: Fonts.body(12.5, color: AppColors.textSecondary, height: 1.35)),
          ),
          const SizedBox(height: Sp.sm),
        ],
        if (pending == null) ...[
          AccountField(controller: phone, label: t('cloudSignIn.mobileNumberWithCountryCode'),
              keyboard: TextInputType.phone, hint: '+91 98765 43210', maxLength: 20, onSubmitted: (_) => _sendCode()),
          ResultButton(label: t('cloudSignIn.sendCode'), icon: Icons.sms_rounded, onTap: busy ? null : _sendCode),
        ] else ...[
          Text(t('cloudSignIn.enterThe6DigitCode', {'value': phone.text.trim()}),
              style: Fonts.body(14, w: FontWeight.w700)),
          const SizedBox(height: Sp.sm),
          AccountField(controller: code, label: t('cloudSignIn.smsCode'), keyboard: TextInputType.number, maxLength: 6,
              onSubmitted: (_) => _verifyCode()),
          ResultButton(label: t('cloudSignIn.verify'), icon: Icons.check_rounded, onTap: busy ? null : _verifyCode),
          _link(t('cloudSignIn.changeNumber'), () => setState(() { pending = null; code.clear(); error = null; })),
        ],
      ];

  List<Widget> _setUpStep() {
    final s = context.watch<AppStore>();
    final u = widget.user!;
    if (checking) {
      return [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: Sp.sm),
        Text(t('accountGate.lookingForBackup'), textAlign: TextAlign.center,
            style: Fonts.body(14, color: AppColors.textSecondary)),
      ];
    }
    if (backupFound != null) {
      final b = backupFound!;
      return [
        Row(children: [
          Icon(Icons.cloud_done_rounded, color: AppColors.success), const SizedBox(width: Sp.sm),
          Expanded(child: Text(t('accountGate.backupFound'), style: Fonts.display(18))),
        ]),
        const SizedBox(height: Sp.xs),
        Text(t('accountGate.backupDetails', {
          'date': b.savedAt == null ? '' : '${shortDate(b.savedAt!.toUtc().toIso8601String())} '
              '${b.savedAt!.hour.toString().padLeft(2, '0')}:${b.savedAt!.minute.toString().padLeft(2, '0')}',
          'learners': b.learners,
        }), style: Fonts.body(14, color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: Sp.md),
        ResultButton(label: t('accountGate.restoreBackup'), icon: Icons.restore_rounded,
            onTap: busy ? null : () => _restoreChosen(true)),
        const SizedBox(height: Sp.sm),
        ResultButton(label: t('accountGate.keepThisDevice'), icon: Icons.phone_android_rounded, filled: false,
            onTap: busy ? null : () => _restoreChosen(false)),
        const SizedBox(height: Sp.xs),
        Text(t('accountGate.keepThisDeviceNote'), textAlign: TextAlign.center,
            style: Fonts.body(12, color: AppColors.textMuted)),
      ];
    }
    if (_checkedUid == u.uid && error != null && cloudProfile == null && !busy) {
      // Could not check for a backup (offline): try again.
      return [ResultButton(label: t('accountGate.tryAgain'), icon: Icons.refresh_rounded,
          onTap: () => _setUpDevice(u))];
    }
    final locals = s.parents.where((p) => !p.contactOnly && p.cloudUid.isEmpty).toList();
    return [
      Row(children: [
        Icon(Icons.verified_user_rounded, color: AppColors.success), const SizedBox(width: Sp.sm),
        Expanded(child: Text(t('accountGate.accountReady', {'email': u.email ?? '', 'phone': u.phoneNumber ?? ''}),
            style: Fonts.body(13.5, w: FontWeight.w700, height: 1.35))),
      ]),
      const SizedBox(height: Sp.md),
      if (cloudProfile != null) ...[
        ResultButton(label: t('accountGate.continueAs', {'name': cloudProfile!.name}), icon: Icons.person_rounded,
            onTap: busy ? null : _continueAsCloudParent),
        _divider(),
      ],
      for (final p in locals) Padding(
        padding: const EdgeInsets.only(bottom: Sp.sm),
        child: ResultButton(label: t('accountGate.thisIsMe', {'name': p.name}), icon: Icons.lock_open_rounded,
            filled: false, onTap: busy ? null : () => _continueAsLocalParent(p)),
      ),
      if (locals.isNotEmpty || cloudProfile != null) Padding(
        padding: const EdgeInsets.only(bottom: Sp.sm),
        child: Text(t('accountGate.orNewParent'), style: Fonts.body(13, w: FontWeight.w700, color: AppColors.textSecondary)),
      ),
      AccountField(controller: name, label: t('parentSetup.yourName'), maxLength: 40),
      Text(t('parentSetup.youAreTheir'), style: Fonts.body(13, w: FontWeight.w700, color: AppColors.textSecondary)),
      const SizedBox(height: Sp.xs),
      Wrap(spacing: Sp.xs, runSpacing: Sp.xs, children: [
        for (final r in _relations)
          ChoiceChip(label: Text(r), selected: relationship == r, onSelected: (_) => setState(() => relationship = r)),
      ]),
      const SizedBox(height: Sp.md),
      Padding(padding: const EdgeInsets.only(bottom: Sp.sm), child: Row(children: [
        Icon(Icons.lock_rounded, size: 18, color: AppColors.textSecondary), const SizedBox(width: Sp.sm),
        Expanded(child: Text(t('parentSetup.nextYouLlCreateA'),
            style: Fonts.body(13, w: FontWeight.w600, color: AppColors.textSecondary))),
      ])),
      ResultButton(label: t('accountGate.finishSetup'), icon: Icons.check_rounded, onTap: busy ? null : _createProfile),
    ];
  }
}
