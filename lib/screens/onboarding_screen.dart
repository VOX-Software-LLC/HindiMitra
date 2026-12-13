import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/accounts.dart';
import '../routes.dart';
import 'accounts/code_pad.dart';
import '../services/feedback.dart';
import '../store/app_store.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import '../widgets/toy_button.dart';
import '../l10n.dart';

final _roles = [
  ('student', '🎓', t('onboarding.iWantToLearnHindi'), t('onboarding.practiceReadingWritingSpeaking')),
  ('parent', '👨‍👩‍👧', t('onboarding.iMSettingUpFor'), t('onboarding.monitorProgressSetGoals')),
  ('teacher', '👩‍🏫', t('onboarding.iMATeacher'), t('onboarding.manageStudentsTrackClassroom')),
];
List<(String, int, String, String, String)> get _goals => [
  ('casual', 5, t('onboarding.n5MinDay'), '🌱', t('onboarding.casualJustGettingStarted')),
  ('regular', 10, t('onboarding.n10MinDay'), '🌿', t('onboarding.regularSteadyProgress')),
  ('serious', 15, t('onboarding.n15MinDay'), '🌳', t('onboarding.seriousFastLearner')),
  ('intense', 20, t('onboarding.n20MinDay'), '🔥', t('onboarding.intenseDedicatedStudent')),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  int step = 0;
  String? role;
  /// Chosen age group; until the family picks one, a child gets the 7–10 default and a learner adult.
  String? ageGroup;
  String get _age => ageGroup ?? (role == 'parent' ? 'kid-7-10' : 'adult');
  String selectedGoal = 'regular';
  final nameCtrl = TextEditingController();
  late final AnimationController _bounce =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);

  @override
  void dispose() { _bounce.dispose(); nameCtrl.dispose(); super.dispose(); }

  Widget _mascot(double size) => RepaintBoundary(child: AnimatedBuilder(
        animation: _bounce,
        builder: (_, __) => Transform.translate(
          offset: Offset(0, -12 * Curves.easeInOut.transform(_bounce.value)),
          child: Text('🦜', style: TextStyle(fontSize: size)),
        ),
      ));

  Future<void> _finish() async {
    hapticSuccess();
    final s = context.read<AppStore>();
    final name = nameCtrl.text.trim().isEmpty ? t('common.student') : nameCtrl.text.trim();
    final g = _goals.firstWhere((x) => x.$1 == selectedGoal);
    final age = _age;
    // The learner's code opens their profile from "Who's using?" next time.
    final st = s.student;
    if (st != null) {
      await showStudentCode(context, StudentAccount.fromJson({...st.toJson(), 'name': name}),
          title: t('onboarding.yourSecretCode', {'name': name}));
      if (!mounted) return;
    }
    s.completeOnboarding(name, age, role, goal: (g.$2 / 3).ceil());
  }

  Widget _optionCard({required bool selected, required String emoji, required String label,
      required String desc, required VoidCallback onTap, double emojiSize = 34}) {
    return Pressable(
      onTap: () { hapticLight(); onTap(); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(Sp.md),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(Rad.xl),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1),
          boxShadow: toyShadow(AppColors.toyShadowColor, 4),
        ),
        child: Row(children: [
          Text(emoji, style: TextStyle(fontSize: emojiSize)),
          const SizedBox(width: Sp.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Fonts.body(15, w: FontWeight.w700,
                color: selected ? AppColors.primaryDark : AppColors.textPrimary)),
            Text(desc, style: Fonts.body(12, color: AppColors.textSecondary, height: 1.35)),
          ])),
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(shape: BoxShape.circle,
                border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: 2)),
            child: selected ? Center(child: Container(width: 12, height: 12,
                decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle))) : null,
          ),
        ]),
      ),
    );
  }

  /// One age-group choice on the age step, shown as a tile with just the range.
  Widget _ageTile(String code, String label) {
    final selected = _age == code;
    return Pressable(
      onTap: () { hapticLight(); setState(() => ageGroup = code); },
      child: Container(
        width: 150,
        padding: const EdgeInsets.symmetric(vertical: Sp.lg, horizontal: Sp.sm),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(Rad.xl),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 2 : 1),
          boxShadow: toyShadow(AppColors.toyShadowColor, 4),
        ),
        child: Text(label, textAlign: TextAlign.center, style: Fonts.body(18, w: FontWeight.w800,
            color: selected ? AppColors.primaryDark : AppColors.textPrimary)),
      ),
    );
  }

  Widget _title(String t, [String? sub]) => Column(children: [
        Text(t, textAlign: TextAlign.center, style: Fonts.display(26, height: 1.3)),
        if (sub != null) ...[
          const SizedBox(height: 4),
          Text(sub, textAlign: TextAlign.center,
              style: Fonts.body(16, color: AppColors.textSecondary, w: FontWeight.w500)),
        ],
        const SizedBox(height: Sp.xl),
      ]);

  @override
  Widget build(BuildContext context) {
    final progress = step / 4;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(children: [
          if (step > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, 0),
              child: Row(children: [
                IconButton(onPressed: () => setState(() => step = step - 1),
                    icon: Icon(Icons.close, size: 28, color: AppColors.textSecondary)),
                Expanded(child: ClipRRect(
                  borderRadius: BorderRadius.circular(9999),
                  child: Container(height: 14, color: AppColors.border, alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 300), widthFactor: progress,
                      child: Container(color: AppColors.success)),
                  ),
                )),
              ]),
            ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Sp.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: KeyedSubtree(key: ValueKey(step), child: _stepBody()),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _stepBody() {
    switch (step) {
      case 0:
        return Column(children: [
          _mascot(104),
          const SizedBox(height: Sp.md),
          Text(t('common.hindimitra'), style: Fonts.display(44)),
          Text(t('onboarding.hindiiSiikho'), style: Fonts.hindi(30, color: AppColors.primary, height: 1.3)),
          const SizedBox(height: Sp.sm),
          Text(t('onboarding.learnHindiTheFunWay'), textAlign: TextAlign.center,
              style: Fonts.body(18, color: AppColors.textSecondary, w: FontWeight.w500)),
          const SizedBox(height: Sp.xxl),
          ToyButton(label: t('onboarding.getStarted'), size: ToySize.lg, fullWidth: true, onPressed: () => setState(() => step = 1)),
          const SizedBox(height: Sp.md),
          // A child whose parent already uses HindiMitra pairs this device with a code.
          ToyButton(label: t('onboarding.iHaveACodeFrom'), variant: ToyVariant.outline, fullWidth: true,
              onPressed: () => openScreen(context, 'PairDevice')),
        ]);
      case 1:
        return Column(children: [
          _title(t('onboarding.howWillYouUseHindimitra')),
          for (final r in _roles)
            _optionCard(selected: role == r.$1, emoji: r.$2, label: r.$3, desc: r.$4,
                onTap: () => setState(() => role = r.$1)),
          const SizedBox(height: Sp.md),
          ToyButton(label: t('onboarding.continue'), size: ToySize.lg, fullWidth: true,
              onPressed: role == null ? null : () => setState(() => step = 2)),
        ]);
      case 2:
        final name = nameCtrl.text.trim();
        return Column(children: [
          _mascot(56),
          const SizedBox(height: Sp.md),
          _title(role == 'parent' ? t('onboarding.whatSYourChildS') : t('onboarding.whatSYourName'),
              role == 'parent' ? t('onboarding.weLlPersonalizeLessonsFor') : t('onboarding.soWeCanPersonalizeYour')),
          TextField(
            controller: nameCtrl, autofocus: true, maxLength: 20, textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            style: Fonts.body(20, w: FontWeight.w600),
            decoration: InputDecoration(
              counterText: '', filled: true, fillColor: AppColors.surface,
              hintText: role == 'parent' ? t('onboarding.childSName') : t('onboarding.yourName'),
              hintStyle: Fonts.body(20, color: AppColors.textSecondary, w: FontWeight.w600),
              contentPadding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: Sp.md),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(Rad.lg),
                  borderSide: BorderSide(color: AppColors.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Rad.lg),
                  borderSide: BorderSide(color: AppColors.border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Rad.lg),
                  borderSide: BorderSide(color: AppColors.primary, width: 2)),
            ),
          ),
          const SizedBox(height: Sp.lg),
          if (name.isNotEmpty)
            Container(
              width: double.infinity, margin: const EdgeInsets.only(bottom: Sp.lg),
              padding: const EdgeInsets.all(Sp.md),
              decoration: BoxDecoration(
                color: Palette.light.sunny.withOpacity(0.2),
                borderRadius: BorderRadius.circular(Rad.xl),
                border: Border.all(color: AppColors.border),
                boxShadow: toyShadow(AppColors.toyShadowColor, 3)),
              child: Row(children: [
                const Text('🦜', style: TextStyle(fontSize: 32)),
                const SizedBox(width: Sp.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('onboarding.namaste', {'name': name}), style: Fonts.hindi(22, height: 1.4)),
                  Text(t('onboarding.niceToMeetYou'), style: Fonts.body(12, color: AppColors.textSecondary, w: FontWeight.w500)),
                ])),
              ]),
            ),
          ToyButton(label: name.isNotEmpty ? t('onboarding.continue') : t('onboarding.skip'), size: ToySize.lg, fullWidth: true,
              onPressed: () => setState(() => step = 3)),
        ]);
      case 3:
        return Column(children: [
          _mascot(56),
          const SizedBox(height: Sp.md),
          _title(role == 'parent' ? t('onboarding.howOldIsYourChild') : t('onboarding.howOldAreYou'),
              t('onboarding.lessonsThatFitThisAge')),
          Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
            for (final a in kAgeGroups) _ageTile(a.$1, a.$2),
          ]),
          const SizedBox(height: Sp.xl),
          ToyButton(label: t('onboarding.continue'), size: ToySize.lg, fullWidth: true,
              onPressed: () => setState(() => step = 4)),
        ]);
      default:
        return Column(children: [
          _title(t('onboarding.setADailyGoal'), t('onboarding.consistentPracticeIsTheKey')),
          for (final g in _goals)
            _optionCard(selected: selectedGoal == g.$1, emoji: g.$4, label: g.$3, desc: g.$5,
                emojiSize: 26, onTap: () => setState(() => selectedGoal = g.$1)),
          Padding(
            padding: const EdgeInsets.only(bottom: Sp.xl),
            child: Text(t('onboarding.youCanChangeThisLater'),
                style: Fonts.body(12, color: AppColors.textSecondary, w: FontWeight.w500)),
          ),
          ToyButton(label: t('onboarding.startLearning'), variant: ToyVariant.success, size: ToySize.lg,
              fullWidth: true, onPressed: _finish),
        ]);
    }
  }
}
