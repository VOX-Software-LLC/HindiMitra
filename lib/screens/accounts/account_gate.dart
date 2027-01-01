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
import 'privacy_notice.dart';
import 'terms_notice.dart';
import '../../l10n.dart';

/// Shows [child] (the app) only once a parent account is set up on this
/// device: signed in with an email or a mobile number, the device's data
/// belongs to that account, and this device has agreed to the current terms.
/// A child's own device paired with a parent's code also gets in. Without the
/// cloud (Firebase failed to start) the app works offline as before.
class AccountGate extends StatelessWidget {
  final Widget child;
  const AccountGate({super.key, required this.child});

  static bool passes(AppStore s, User? u) {
    if (u != null && u.isAnonymous) return s.learners.any((k) => k.paired);
    return CloudAccounts.hasAccount(u) && s.accountUid == u!.uid &&
        s.parents.any((p) => p.cloudUid == u.uid && !p.contactOnly) && s.termsCurrent;
  }

  @override
  Widget build(BuildContext context) {
    if (!Cloud.ready) return child;
    return StreamBuilder<User?>(
      stream: Cloud.auth.userChanges(), initialData: Cloud.auth.currentUser,
      builder: (context, snap) {
        // Rebuild when the account, the parents' links or the terms change, not on every store change.
        context.select<AppStore, String>((s) =>
            '${s.accountUid}|${s.parents.map((p) => p.cloudUid).join(',')}|${s.learners.where((k) => k.paired).length}|${s.termsCurrent}');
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

enum _Step { signIn, setUp, agree }

class _AccountGateScreenState extends State<AccountGateScreen> {
  final email = TextEditingController(), password = TextEditingController(), password2 = TextEditingController(),
      phone = TextEditingController(text: '+91 '), code = TextEditingController();
  /// signIn: 'signIn' (email, the main way) | 'create' (new email account) | 'phone' (mobile number + code).
  String mode = 'signIn';
  PhoneSignIn? pending;
  bool busy = false;

  // The terms tick box: shown while this device has not agreed to the current terms.
  // Sign-in waits until it is ticked; ticking records the agreement on this device.
  late final bool _askTerms;
  bool _termsTicked = false;
  bool get _termsOk => !_askTerms || _termsTicked;
  bool get _canSignIn => !busy && _termsOk;
  String? error, notice;

  // Setting up the device for the account.
  String? _checkedUid;
  bool checking = false;

  _Step get step {
    final u = widget.user;
    if (u == null || u.isAnonymous) return _Step.signIn;
    // A parent who signed in before the terms changed agrees to them first.
    return context.read<AppStore>().termsCurrent ? _Step.setUp : _Step.agree;
  }

  @override
  void initState() {
    super.initState();
    _askTerms = !context.read<AppStore>().termsCurrent;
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
    if (step == _Step.setUp && _checkedUid != u!.uid) {
      _checkedUid = u.uid;
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _setUpDevice(u); });
    }
  }

  /// Ticking records the agreement on this device straight away, so the parent
  /// is not asked again until the terms change.
  Future<void> _setTermsTicked(bool? ticked) async {
    setState(() => _termsTicked = ticked ?? false);
    await context.read<AppStore>().setTermsAgreed(_termsTicked);
    // A parent asked again is now past the terms: the set-up can run.
    if (mounted) _afterUserChange();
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
    if (!_termsOk) return;
    final mail = email.text.trim();
    if (!_emailOk.hasMatch(mail)) return setState(() => error = t('parentSetup.thatEmailDoesNotLook'));
    if (mode == 'create') {
      if (password.text.length < 8) return setState(() => error = t('accountGate.passwordTooShort'));
      if (password.text != password2.text) return setState(() => error = t('accountGate.passwordsDoNotMatch'));
    }
    await _work(() async {
      if (mode == 'create') {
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
    if (!_termsOk) return;
    if (phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      return setState(() => error = t('parentSetup.thatPhoneNumberLooksToo'));
    }
    await _work(() async {
      final p = await CloudAccounts.startPhoneSignIn(phone.text);
      if (mounted) setState(() => pending = p);
    });
  }

  Future<void> _verifyCode() async {
    if (!_termsOk) return;
    if (code.text.trim().length != 6) return setState(() => error = t('cloudAccounts.thatCodeIsNotRight2'));
    await _work(() async { await pending!.confirm(code.text); });
  }

  Future<void> _useAnotherAccount() async {
    await CloudAccounts.signOut();
    if (mounted) setState(() { pending = null; error = null; notice = null; mode = 'signIn'; });
  }

  // ── Setting up this device for the account ──────────────────────────────

  /// No questions: the account's backup comes back if there is one, and the
  /// account's parent is linked or created (no PIN until they choose one in
  /// Parent Hub settings). Then the app opens on "My children".
  Future<void> _setUpDevice(User u) async {
    final s = context.read<AppStore>();
    setState(() { checking = true; error = null; });
    try {
      // Same account as before (signed out and in again): its data is already here.
      if (s.accountUid == u.uid && _linkedParent(s, u) != null) return;
      final info = await BackupService.fetchInfo(u.uid);
      if (!mounted) return;
      final otherAccount = s.accountUid.isNotEmpty && s.accountUid != u.uid;
      if (info != null) {
        await BackupService.restore(s, u.uid);
      } else if (otherAccount) {
        // Another account's data does not stay on this device.
        await s.importSnapshot(const {}, uid: '');
      }
      await _linkParent(s, u);
    } on CloudError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  ParentAccount? _linkedParent(AppStore s, User u) =>
      s.parents.where((p) => p.cloudUid == u.uid && !p.contactOnly).firstOrNull;

  /// The account's parent on this device: already linked, the same parent
  /// from another device (same Parent ID), one set up here before accounts,
  /// or a new one named after the account.
  Future<void> _linkParent(AppStore s, User u) async {
    if (_linkedParent(s, u) != null) return _finish(s, u);
    final cp = await CloudAccounts.fetchParent();
    final ParentAccount p;
    if (cp != null && cp.parentId.isNotEmpty) {
      p = s.restoreParent(id: cp.parentId, uid: u.uid, name: cp.name, relationship: cp.relationship,
          phone: u.phoneNumber ?? cp.phone, email: u.email ?? cp.email);
    } else {
      p = s.parents.where((x) => !x.contactOnly && x.cloudUid.isEmpty).firstOrNull ??
          s.createParent(name: _accountName(u), phone: u.phoneNumber ?? '', email: u.email ?? '');
    }
    // Children already on this device without a parent belong to this one.
    for (final k in s.learners) {
      if (s.recordOf(k.id).onboarded && k.parentIds.isEmpty) s.linkParent(k.id, p.id);
    }
    await _connect(s, u, p.id);
  }

  /// "Priya Sharma" from Google, else "priya" from priya@gmail.com.
  static String _accountName(User u) {
    final n = (u.displayName ?? '').trim();
    if (n.isNotEmpty) return n;
    final mail = (u.email ?? '').split('@').first.trim();
    return mail.isNotEmpty ? mail : t('common.parent');
  }

  /// The account owns this device's data from now on; a full backup follows.
  Future<void> _finish(AppStore s, User u) async {
    final p = _linkedParent(s, u);
    if (p != null) s.updateParent(p.id, phone: u.phoneNumber ?? p.phone, email: u.email ?? p.email);
    s.setAccountUid(u.uid);
    await CloudAccounts.saveAccountProfile();
    BackupService.backupNow(force: true);
  }

  /// Links parent [id] to the account (it may get a new Parent ID if its ID
  /// is taken) and backs up their children, then opens the app.
  Future<void> _connect(AppStore s, User u, String id) async {
    // A null phone (email sign-in) leaves the parent's phone as it is.
    s.updateParent(id, phone: u.phoneNumber, email: u.email ?? '');
    s.setParentCloud(id, u.uid);
    try {
      await CloudAccounts.connectParent(s, id);
    } on CloudError catch (e) {
      // The parent is linked either way; the backup is retried automatically.
      debugPrint('Account set-up: ${e.message}');
    }
    await _finish(s, u);
  }

  // ── UI ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (step) {
      _Step.signIn => switch (mode) {
          'phone' => (t('accountGate.welcomeTitle'), t('accountGate.welcomePhoneIntro')),
          'create' => (t('accountGate.createYourParentAccount'), t('accountGate.createIntro')),
          _ => (t('accountGate.welcomeBack'), t('accountGate.signInIntro')),
        },
      _Step.setUp => (t('accountGate.almostDone'), t('accountGate.setUpIntro')),
      _Step.agree => (t('terms.updatedTitle'), t('terms.updatedIntro')),
    };
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: screenScroll(maxWidth: 480, padding: const EdgeInsets.fromLTRB(Sp.md, Sp.lg, Sp.md, Sp.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _brand(),
        const SizedBox(height: Sp.lg),
        Text(title, textAlign: TextAlign.center, style: Fonts.display(26, height: 1.15)),
        const SizedBox(height: 4),
        Text(subtitle, textAlign: TextAlign.center,
            style: Fonts.body(14, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: Sp.lg),
        ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...switch (step) {
            _Step.signIn => _signInStep(),
            _Step.setUp => _setUpStep(),
            _Step.agree => _termsRow(),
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
        TextButton(onPressed: () => showPrivacyNotice(context),
            child: Text(t('privacy.title'), style: Fonts.body(13, w: FontWeight.w700, color: AppColors.primary))),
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

  /// The terms tick box: shown while this device has not agreed to the current terms.
  List<Widget> _termsRow() {
    if (!_askTerms) return const [];
    return [
      // Its own Material: a ListTile may not sit on the card's coloured box.
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          value: _termsTicked, onChanged: busy ? null : _setTermsTicked,
          contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading,
          title: Text(t('terms.agreeCheckbox'), style: Fonts.body(14, w: FontWeight.w700)),
        ),
      ),
      _link(t('terms.readTerms'), () => showTermsNotice(context)),
      const SizedBox(height: Sp.sm),
    ];
  }

  Widget _link(String label, VoidCallback onTap) => TextButton(onPressed: busy ? null : onTap,
      child: Text(label, textAlign: TextAlign.center, style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary)));

  List<Widget> _signInStep() {
    final google = ResultButton(label: t('cloudSignIn.continueWithGoogle'), icon: Icons.account_circle_rounded,
        filled: false, onTap: !_canSignIn ? null : () => _work(() async { await CloudAccounts.signInWithGoogle(); }));
    if (mode == 'phone') {
      // The main way in: mobile number, then the code (like WhatsApp or Instagram).
      return [
        ..._termsRow(),
        ..._phoneFields(),
        _divider(),
        google,
        _link(t('accountGate.useEmailInstead'), () => setState(() { mode = 'signIn'; pending = null; error = null; })),
      ];
    }
    final creating = mode == 'create';
    return [
      Row(children: [_tab('create', t('accountGate.newAccount')), _tab('signIn', t('cloudSignIn.signIn'))]),
      const SizedBox(height: Sp.lg),
      ..._termsRow(),
      ..._emailFields(confirm: creating),
      ResultButton(label: creating ? t('cloudSignIn.createAccount') : t('cloudSignIn.signIn'),
          icon: creating ? Icons.arrow_forward_rounded : Icons.login_rounded, onTap: _canSignIn ? _emailSubmit : null),
      if (!creating) _link(t('accountGate.forgotPassword'), _forgotPassword),
      _divider(),
      google,
      if (kPhoneSignInEnabled)
        _link(t('accountGate.useMobileInstead'), () => setState(() { mode = 'phone'; error = null; notice = null; pending = null; })),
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

  List<Widget> _phoneFields() => [
        if (pending == null) ...[
          AccountField(controller: phone, label: t('cloudSignIn.mobileNumberWithCountryCode'),
              keyboard: TextInputType.phone, hint: '+91 98765 43210', maxLength: 20, onSubmitted: (_) => _sendCode()),
          ResultButton(label: t('cloudSignIn.sendCode'), icon: Icons.sms_rounded, onTap: _canSignIn ? _sendCode : null),
        ] else ...[
          Text(t('cloudSignIn.enterThe6DigitCode', {'value': phone.text.trim()}),
              style: Fonts.body(14, w: FontWeight.w700)),
          const SizedBox(height: Sp.sm),
          AccountField(controller: code, label: t('cloudSignIn.smsCode'), keyboard: TextInputType.number, maxLength: 6,
              onSubmitted: (_) => _verifyCode()),
          ResultButton(label: t('cloudSignIn.verify'), icon: Icons.check_rounded, onTap: _canSignIn ? _verifyCode : null),
          _link(t('cloudSignIn.changeNumber'), () => setState(() { pending = null; code.clear(); error = null; })),
        ],
      ];

  List<Widget> _setUpStep() {
    final u = widget.user!;
    if (!checking && error != null && !busy) {
      // Could not reach the cloud (offline): try again.
      return [ResultButton(label: t('accountGate.tryAgain'), icon: Icons.refresh_rounded,
          onTap: () => _setUpDevice(u))];
    }
    return [
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: Sp.sm),
      Text(t('accountGate.lookingForBackup'), textAlign: TextAlign.center,
          style: Fonts.body(14, color: AppColors.textSecondary)),
    ];
  }
}
