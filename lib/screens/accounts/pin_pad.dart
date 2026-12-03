import 'dart:async';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/accounts.dart';
import '../../routes.dart';
import '../../services/cloud.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import 'account_widgets.dart';
import 'code_pad.dart';
import '../../l10n.dart';

/// The old 4-digit parent PIN pad: a [CodePad] with only the numbers.
class PinPad extends StatelessWidget {
  final int length;
  final Future<String?> Function(String pin) onComplete;
  final DateTime? lockedUntil;
  final String? message;
  final VoidCallback? onAccepted;
  const PinPad({super.key, this.length = 4, required this.onComplete, this.onAccepted, this.lockedUntil, this.message});
  @override
  Widget build(BuildContext context) => CodePad(length: length, digitsOnly: true, visible: false,
      onComplete: onComplete, onAccepted: onAccepted, lockedUntil: lockedUntil, message: message);
}

/// Full-screen page around a [CodePad], laid out like a phone lock screen:
/// the avatar (or a shield), title and subtitle at the top, the pad's slots
/// and keyboard at the bottom, and an optional link (e.g. "Forgot PIN?").
class PinScreen extends StatelessWidget {
  final String title;
  final String? subtitle, avatarName;
  final Widget pad;
  final Widget? footer, avatar;
  const PinScreen({super.key, required this.title, this.subtitle, this.avatarName, this.avatar, required this.pad, this.footer});
  @override
  Widget build(BuildContext context) {
    final top = Column(mainAxisSize: MainAxisSize.min, children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface, boxShadow: softShadow(AppColors.primary)),
          child: avatar ?? (avatarName != null ? learnerAvatar(avatarName!, '', size: 80, ring: AppColors.success)
              : Container(width: 80, height: 80, decoration: BoxDecoration(gradient: toneGradient(AppColors.success),
                  shape: BoxShape.circle), child: const Icon(Icons.shield_rounded, color: Colors.white, size: 38))),
        ),
        Positioned(right: -2, bottom: -2, child: Container(width: 32, height: 32,
            decoration: BoxDecoration(gradient: toneGradient(AppColors.primary), shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 2.5)),
            child: const Icon(Icons.lock_rounded, size: 16, color: Colors.white))),
      ]),
      const SizedBox(height: Sp.md),
      Text(title, textAlign: TextAlign.center, style: Fonts.display(26, height: 1.15)),
      if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(subtitle!, textAlign: TextAlign.center,
          style: Fonts.body(15, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.35))),
    ]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: Column(children: [
        HeaderBar(title: '', onBack: () => Navigator.of(context).maybePop()),
        Expanded(child: LayoutBuilder(builder: (_, c) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Sp.md),
          child: ConstrainedBox(
            // At least the screen's height: the title sits at the top, the
            // pad at the bottom near the thumbs, like a phone lock screen.
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Padding(padding: const EdgeInsets.only(top: Sp.sm, bottom: Sp.lg), child: PopIn(child: top)),
                Padding(padding: const EdgeInsets.only(bottom: Sp.md), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  pad,
                  if (footer != null) Padding(padding: const EdgeInsets.only(top: Sp.xs), child: footer!),
                ])),
              ],
            ))),
          ),
        ))),
      ])),
    );
  }
}

/// Asks [p] for their PIN on a full screen. True once it is right. Wrong
/// PINs count towards the lock in [AppStore.checkParentPin]. An old 4-digit
/// PIN still opens, then the parent is asked for a 6-character one.
Future<bool> verifyParentPin(BuildContext context, ParentAccount p) async {
  final s = context.read<AppStore>();
  // No PIN chosen yet (set up at sign-in): parent mode opens straight away.
  // "Stay unlocked" chosen a little while ago on this device.
  if (!p.askPin || (!p.legacyPin && s.parentStillUnlocked(p.id))) {
    s.markLastUser(p.id);
    return true;
  }
  final ok = await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute(
      builder: (_) => _VerifyPin(parentId: p.id), settings: RouteSettings(name: t('pinPad.parentpin'))));
  if (ok != true || !context.mounted) return false;
  s.markLastUser(p.id);
  if (p.legacyPin) await _upgradePin(context, p);
  return true;
}

/// Moves a parent from an old 4-digit PIN to a 6-character one. If they
/// go back, they are asked again next time.
Future<void> _upgradePin(BuildContext context, ParentAccount p) async {
  final go = await confirmDialog(context, title: t('pinPad.newAStrongerPin'),
      message: t('pinPad.parentPinsAreNow6'),
      confirmLabel: t('pinPad.setNewPin'), cancelLabel: t('pinPad.later'));
  if (!go || !context.mounted) return;
  final pin = await createPin(context, parentId: p.id);
  if (pin == null || !context.mounted) return;
  context.read<AppStore>().updateParent(p.id, pin: pin);
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t('pinPad.newPinSaved'))));
}

class _VerifyPin extends StatefulWidget {
  final String parentId;
  const _VerifyPin({required this.parentId});
  @override
  State<_VerifyPin> createState() => _VerifyPinState();
}

class _VerifyPinState extends State<_VerifyPin> {
  bool stay = false;
  /// Minutes "Stay unlocked" keeps the Parent Hub open on this device.
  static const stayMinutes = 15;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final parentId = widget.parentId;
    final p = s.parentById(parentId);
    if (p == null) return const SizedBox.shrink();
    final left = AppStore.pinFreeTries - s.pinFailures(parentId);
    Future<String?> check(String pin) async => switch (s.checkParentPin(parentId, pin)) {
          PinCheck.ok => null,
          PinCheck.locked => t('pinPad.tooManyWrongPins'),
          PinCheck.wrong => left - 1 <= 2
              ? tn('pinPad.wrongPin', left - 1)
              : t('pinPad.wrongPinTryAgain'),
        };
    void accepted() {
      s.keepParentUnlocked(parentId, stay ? stayMinutes : 0);
      Navigator.of(context).pop(true);
    }
    return PinScreen(
      title: t('pinPad.hiName', {'name': p.name.split(' ').first}),
      subtitle: p.legacyPin ? t('pinPad.enterYour4DigitParent')
          : t('pinPad.enterYour6CharacterParent'),
      avatarName: p.name,
      pad: p.legacyPin
          ? PinPad(lockedUntil: s.pinLockedUntil(parentId), onComplete: check, onAccepted: accepted)
          // Dots, not letters: someone looking over a parent's shoulder sees nothing.
          : CodePad(visible: false, lockedUntil: s.pinLockedUntil(parentId), onComplete: check, onAccepted: accepted),
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!p.legacyPin) RememberSwitch(
          value: stay, onChanged: (v) => setState(() => stay = v),
          label: t('pinPad.stayUnlockedForMinutes', {'stayMinutes': stayMinutes}),
          hint: t('pinPad.comeBackToTheParent'),
        ),
        TextButton(
          onPressed: () => _forgotPin(context, p),
          child: Text(t('pinPad.forgotPin'), style: Fonts.body(14, w: FontWeight.w800, color: AppColors.primaryDark)),
        ),
      ]),
    );
  }
}

/// A forgotten PIN is reset by signing in to the parent's cloud account
/// again. Without one (or while the cloud is not set up), a grown-up check
/// that young children can't answer guards the reset instead.
Future<void> _forgotPin(BuildContext context, ParentAccount p) async {
  final canCloud = Cloud.ready && p.cloudUid.isNotEmpty;
  if (!canCloud) {
    await _offlinePinReset(context, p);
    return;
  }
  final go = await confirmDialog(context, title: t('pinPad.resetYourPin'),
      message: t('pinPad.signInToYourParent', {'value': p.email.isNotEmpty ? p.email : p.phone}),
      confirmLabel: t('pinPad.signIn'), cancelLabel: t('common.cancel'));
  if (!go || !context.mounted) return;
  final u = await openScreen<User>(context, 'CloudSignIn');
  if (u == null || !context.mounted) return;
  if (u.uid != p.cloudUid) {
    await showInfoDialog(context, t('pinPad.differentAccount'),
        t('pinPad.thatIsNotSAccount', {'name': p.name}));
    return;
  }
  final pin = await createPin(context, title: t('pinPad.chooseANewPin'), parentId: p.id);
  if (pin == null || !context.mounted) return;
  context.read<AppStore>().updateParent(p.id, pin: pin);
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t('pinPad.pinChangedEnterItTo'))));
}

/// Resets a forgotten PIN on this device without the cloud: the parent
/// answers a grown-up question (a 2-digit multiplication), then picks a new
/// PIN. Children's progress is not touched. Three wrong answers end it.
Future<void> _offlinePinReset(BuildContext context, ParentAccount p) async {
  final go = await confirmDialog(context, title: t('pinPad.resetYourPin'),
      message: t('pinPad.offlineResetIntro'),
      confirmLabel: t('pinPad.continue'), cancelLabel: t('common.cancel'));
  if (!go || !context.mounted) return;
  final passed = await showDialog<bool>(context: context, barrierDismissible: false,
      builder: (_) => const _GrownUpCheck());
  if (passed != true || !context.mounted) return;
  final pin = await createPin(context, title: t('pinPad.chooseANewPin'), parentId: p.id);
  if (pin == null || !context.mounted) return;
  context.read<AppStore>().updateParent(p.id, pin: pin);
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t('pinPad.pinChangedEnterItTo'))));
}

/// "What is 17 × 23?": pops true when answered right, false after three
/// wrong answers or Cancel. Each wrong answer asks a new question.
class _GrownUpCheck extends StatefulWidget {
  const _GrownUpCheck();
  @override
  State<_GrownUpCheck> createState() => _GrownUpCheckState();
}

class _GrownUpCheckState extends State<_GrownUpCheck> {
  static const _tries = 3;
  final _answer = TextEditingController();
  final _rnd = Random.secure();
  late int a, b;
  int wrong = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    a = 12 + _rnd.nextInt(18);
    b = 13 + _rnd.nextInt(17);
    _answer.clear();
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _submit() {
    if (int.tryParse(_answer.text.trim()) == a * b) {
      Navigator.of(context).pop(true);
      return;
    }
    wrong++;
    if (wrong >= _tries) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      error = tn('pinPad.grownUpWrong', _tries - wrong);
      _next();
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rad.xl)),
        title: Text(t('pinPad.grownUpCheck'), style: Fonts.display(20)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('pinPad.grownUpQuestion', {'a': a, 'b': b}), style: Fonts.body(15, color: AppColors.textSecondary)),
          const SizedBox(height: Sp.md),
          AccountField(controller: _answer, label: t('pinPad.answer'), keyboard: TextInputType.number, maxLength: 4,
              formatters: [FilteringTextInputFormatter.digitsOnly], onSubmitted: (_) => _submit()),
          if (error != null) Text(error!, style: Fonts.body(13, w: FontWeight.w700, color: AppColors.error)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false),
              child: Text(t('common.cancel'), style: Fonts.body(15, w: FontWeight.w800, color: AppColors.primary))),
          TextButton(onPressed: _submit,
              child: Text(t('pinPad.check'), style: Fonts.body(15, w: FontWeight.w800, color: AppColors.primary))),
        ],
      );
}

/// Asks for a new 6-character parent PIN (letters and numbers) twice.
/// Easy ones (AAA222, ABC234) and ones matching a child's code or another
/// parent's PIN are refused ([AppStore.parentPinProblem]). Returns the PIN,
/// or null if the parent went back. [parentId] is the parent changing theirs.
Future<String?> createPin(BuildContext context, {String? title, String? parentId}) => Navigator.of(context, rootNavigator: true)
    .push<String>(MaterialPageRoute(builder: (_) => _CreatePin(title: title, parentId: parentId),
        settings: RouteSettings(name: t('pinPad.createpin'))));

class _CreatePin extends StatefulWidget {
  final String? title, parentId;
  const _CreatePin({this.title, this.parentId});
  @override
  State<_CreatePin> createState() => _CreatePinState();
}

class _CreatePinState extends State<_CreatePin> {
  String? first;
  final _pad = GlobalKey<CodePadState>();

  static String problemMessage(String reason) => switch (reason) {
        'mix' => t('pinPad.useLettersAndNumbersLike'),
        'same' => t('pinPad.useAtLeast3Different'),
        'sequence' => t('pinPad.lettersAndNumbersInA'),
        'taken' => t('pinPad.thatSAChildS'),
        _ => t('pinPad.thatPinCanTBe'),
      };

  @override
  Widget build(BuildContext context) => PinScreen(
        title: first == null ? (widget.title ?? t('pinPad.createAParentPin')) : t('pinPad.enterItAgain'),
        subtitle: first == null
            ? t('pinPad.n6LettersAndNumbersYour')
            : t('pinPad.toMakeSureItS'),
        pad: CodePad(
          key: _pad,
          onComplete: (pin) async {
            if (first == null) {
              final problem = context.read<AppStore>().parentPinProblem(pin, parentId: widget.parentId);
              if (problem != null) return problemMessage(problem);
              setState(() => first = pin);
              _pad.currentState?.reset();
              return null;
            }
            if (pin != first) {
              setState(() => first = null);
              _pad.currentState?.reset();
              return t('pinPad.thePinsDidnTMatch');
            }
            Navigator.of(context).pop(pin);
            return null;
          },
        ),
        footer: Padding(
          padding: const EdgeInsets.only(top: Sp.sm),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (int i = 0; i < 2; i++) Container(margin: const EdgeInsets.symmetric(horizontal: 4), width: i == (first == null ? 0 : 1) ? 22 : 8,
                height: 8, decoration: BoxDecoration(color: i == (first == null ? 0 : 1) ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(9999))),
          ]),
        ),
      );
}

/// A PIN check against [check] with no lock (kept for older callers).
Future<String?> checkPinScreen(BuildContext context, {required String title, required bool Function(String) check}) =>
    Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(builder: (ctx) => PinScreen(
      title: title,
      pad: CodePad(visible: false, onComplete: (pin) async {
        if (!check(pin)) return t('pinPad.wrongPinTryAgain');
        Navigator.of(ctx).pop(pin);
        return null;
      }),
    )));
