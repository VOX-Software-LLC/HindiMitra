import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_session.dart';
import '../data/accounts.dart';
import '../routes.dart';
import '../services/cloud.dart';
import '../services/cloud_accounts.dart';
import '../store/app_store.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import '../widgets/toy_button.dart';
import 'accounts/account_widgets.dart';
import 'accounts/pin_pad.dart';
import '../l10n.dart';

/// First screen once the parent is signed in: "My children". Every child on
/// this phone sits in a row at the top; tapping one opens their learning app
/// straight away, and "Add child" adds as many as the family needs. The
/// Parent Hub (progress, homework, reports) is one tap below.
class ChildrenScreen extends StatelessWidget {
  const ChildrenScreen({super.key});

  /// The parent this phone belongs to: the signed-in account's, else the
  /// first parent set up here. Null on a child's own paired device.
  static ParentAccount? parentOf(AppStore s) {
    final uid = CloudAccounts.user?.uid;
    final own = s.parents.where((p) => !p.contactOnly).toList();
    return own.where((p) => uid != null && p.cloudUid == uid).firstOrNull ?? own.firstOrNull;
  }

  void _openChild(BuildContext context, String id) {
    final s = context.read<AppStore>();
    // A parent's phone: no secret code for their own children.
    s.setRemembered(id, true);
    s.markLastUser(id);
    AppSession.enterLearner(context, id);
  }

  Future<void> _addChild(BuildContext context) async {
    final st = await showAddLearnerDialog(context, parentId: parentOf(context.read<AppStore>())?.id);
    if (st == null || !context.mounted) return;
    _openChild(context, st.id);
  }

  Future<void> _openParentHub(BuildContext context, ParentAccount p) async {
    if (await verifyParentPin(context, p) && context.mounted) {
      openScreen(context, 'ParentHub', {'parentId': p.id});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    int lastFirst(String a, String b) => (b == s.lastUserId ? 1 : 0) - (a == s.lastUserId ? 1 : 0);
    final kids = s.learners.where((k) => s.recordOf(k.id).onboarded).toList()..sort((a, b) => lastFirst(a.id, b.id));
    final parent = parentOf(s);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Sp.md, Sp.lg, Sp.md, Sp.xl),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PopIn(child: Row(children: [
            Container(width: 44, height: 44, alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14),
                    boxShadow: toyShadow(AppColors.primaryDark, 3)),
                child: const Text('🦜', style: TextStyle(fontSize: 24))),
            const SizedBox(width: Sp.sm + 2),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('children.myChildren'), style: Fonts.display(26, height: 1.05)),
              Text(t('children.mereBachche'), style: Fonts.hindi(15, color: AppColors.textSecondary, height: 1.2)),
            ])),
          ])),
          const SizedBox(height: Sp.lg),

          // ── Children, at the top ──
          PopIn(delayMs: 80, child: ToyCard(child: kids.isEmpty
              ? Column(children: [
                  const Text('🧒👧', style: TextStyle(fontSize: 44)),
                  const SizedBox(height: Sp.sm),
                  Text(t('children.addYourFirstChild'), textAlign: TextAlign.center, style: Fonts.display(20)),
                  const SizedBox(height: 4),
                  Text(t('children.addEachChildNote'), textAlign: TextAlign.center,
                      style: Fonts.body(14, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.4)),
                  const SizedBox(height: Sp.md),
                  ToyButton(label: t('children.addChild'), fullWidth: true, onPressed: () => _addChild(context),
                      trailing: const Icon(Icons.add_rounded, size: 20, color: Colors.white)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('children.tapAChildToStart'),
                      style: Fonts.body(14, w: FontWeight.w700, color: AppColors.textSecondary)),
                  const SizedBox(height: Sp.md),
                  Wrap(spacing: Sp.md, runSpacing: Sp.md, children: [
                    for (final k in kids) _ChildTile(
                      name: k.name, avatar: k.avatar, stars: s.recordOf(k.id).totalStars, last: k.id == s.lastUserId,
                      onTap: () => _openChild(context, k.id),
                    ),
                    _ChildTile(name: t('children.addChild'), add: true, onTap: () => _addChild(context)),
                  ]),
                ]))),

          // ── Parent Hub ──
          if (parent != null) ...[
            const SizedBox(height: Sp.md),
            PopIn(delayMs: 160, child: Pressable(
              onTap: () => _openParentHub(context, parent),
              child: Container(
                padding: const EdgeInsets.all(Sp.md),
                decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(Rad.xl),
                    boxShadow: toyShadow(shade(AppColors.success, 0.2), 3)),
                child: Row(children: [
                  const Text('👨‍👩‍👧', style: TextStyle(fontSize: 30)),
                  const SizedBox(width: Sp.sm + 2),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('children.parentHub'), style: Fonts.display(20, color: Colors.white)),
                    Text(t('children.parentHubNote'),
                        style: Fonts.body(13, w: FontWeight.w600, color: Colors.white.withOpacity(0.92))),
                  ])),
                  Icon(parent.askPin ? Icons.lock_rounded : Icons.arrow_forward_rounded, color: Colors.white),
                ]),
              ),
            )),
          ],

          // A child's own phone can still join their record with a parent's code.
          if (Cloud.ready) ...[
            const SizedBox(height: Sp.lg),
            Center(child: TextButton.icon(
              onPressed: () => openScreen(context, 'PairDevice'),
              icon: Icon(Icons.link_rounded, color: AppColors.primaryDark),
              label: Text(t('persona.joinWithACodeFrom'),
                  style: Fonts.body(14, w: FontWeight.w800, color: AppColors.primaryDark)),
            )),
          ],
        ]))),
      )),
    );
  }
}

/// One child (avatar, name, stars) or the "Add child" tile.
class _ChildTile extends StatelessWidget {
  final String name, avatar;
  final int? stars;
  final bool add, last;
  final VoidCallback onTap;
  const _ChildTile({required this.name, this.avatar = '', this.stars, this.add = false, this.last = false,
      required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: name,
        child: Pressable(onTap: onTap, child: SizedBox(width: 88, child: Column(children: [
          Container(
            width: 72, height: 72, alignment: Alignment.center,
            decoration: BoxDecoration(
              color: add ? AppColors.surface : Color.lerp(AppColors.primary, Colors.white, 0.75),
              shape: BoxShape.circle,
              border: Border.all(color: last ? AppColors.primary : AppColors.border, width: last ? 3 : 2),
              boxShadow: toyShadow(AppColors.toyShadowColor, 3)),
            child: add ? Icon(Icons.add_rounded, size: 34, color: AppColors.primaryDark)
                : avatar.isNotEmpty ? Text(avatar, style: const TextStyle(fontSize: 34))
                : Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: Fonts.display(30, color: AppColors.primaryDark)),
          ),
          const SizedBox(height: 6),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: Fonts.body(14, w: FontWeight.w800, color: add ? AppColors.primaryDark : AppColors.textPrimary)),
          if (stars != null) Text('⭐ $stars', style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary)),
        ]))),
      );
}
