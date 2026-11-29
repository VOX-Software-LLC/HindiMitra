import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../store/app_store.dart';
import '../theme/app_theme.dart';
import '../theme/palette.dart';
import '../widgets/menu_tiles.dart';
import '../widgets/toy_button.dart';
import 'translation_screen.dart';
import '../l10n.dart';

class _Feature {
  final String id, emoji, title, hindi, what, why;
  final Color color;
  final bool preview;
  const _Feature(this.id, this.emoji, this.title, this.hindi, this.what, this.why, this.color, {this.preview = false});
}

final _features = [
  _Feature('translation', '🔁', t('upcoming.translation'), t('upcoming.anuvaada'),
      t('upcoming.typeOrSayASentence'),
      t('upcoming.soYouCanUseHindi'),
      Color(0xFF1E88E5), preview: true),
  _Feature('languages', '🌏', t('upcoming.learnFromYourLanguage'), t('upcoming.apaniiBhaashaaSeSiikhen'),
      t('upcoming.learnHindiThroughMarathiBengali'),
      t('upcoming.everyoneLearnsBestInThe'),
      Color(0xFF00897B)),
  _Feature('handwriting', '🤖', t('upcoming.smartHandwritingCheck'), t('upcoming.smaartaLikhaavataJaancha'),
      t('upcoming.anAiCheckerThatReads'),
      t('upcoming.fasterFriendlierFeedbackLikeA'),
      Color(0xFF6E4EDF)),
  _Feature('speech', '🎙️', t('upcoming.speakScore'), t('upcoming.boloAuraAnkaPaao'),
      t('upcoming.realPronunciationScoringWithThe'),
      t('upcoming.speakingIsHalfOfA'),
      Color(0xFFE91E63)),
  _Feature('stories', '📚', t('upcoming.storyLibraryWithAudio'), t('upcoming.aavaajVaaliiKahaaniyaan'),
      t('upcoming.dozensOfShortHindiStories'),
      t('upcoming.readingRealStoriesIsThe'),
      Color(0xFFF57C00)),
  _Feature('classes', '🏫', t('upcoming.classesTeachers'), t('upcoming.kakshaaAuraShikshaka'),
      t('upcoming.classCodesHomeworkAndA'),
      t('upcoming.soSchoolsAndTutorsCan'),
      Color(0xFF3949AB)),
  _Feature('sync', '☁️', t('upcoming.familyAccountsSync'), t('upcoming.parivaaraKhaataa'),
      t('upcoming.signInToKeepProgress'),
      t('upcoming.neverLoseStarsAndStreaks'),
      Color(0xFF0288D1)),
  _Feature('certificates', '🏅', t('upcoming.certificates'), t('upcoming.pramaanaPatra'),
      t('upcoming.finishAllTestsInA'),
      t('upcoming.aProudMomentAndProof'),
      Color(0xFFC0A000)),
];

/// Upcoming tab: what is being built next and why, with "Remind me" toggles
/// and a working preview of Translation.
class UpcomingScreen extends StatelessWidget {
  const UpcomingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.xxl),
          child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroBanner(color: const Color(0xFF3949AB), icon: const Text('🚀', style: TextStyle(fontSize: 28)),
                  title: t('upcoming.jaldaAaRahaaHai'), subtitle: t('upcoming.comingSoon'),
                  stats: [('${_features.length}', t('upcoming.newFeatures'))]),
              Padding(
                padding: const EdgeInsets.fromLTRB(Sp.xs, Sp.md, Sp.xs, Sp.sm),
                child: Text(
                    t('upcoming.hindimitraKeepsGrowingHereIs'),
                    style: Fonts.body(14, w: FontWeight.w600, color: AppColors.textSecondary, height: 1.45)),
              ),
              LayoutBuilder(builder: (_, c) {
                final cols = c.maxWidth >= 760 ? 2 : 1;
                final w = (c.maxWidth - Sp.md * (cols - 1)) / cols;
                return Wrap(spacing: Sp.md, runSpacing: Sp.md, children: [
                  for (final f in _features) SizedBox(width: w, child: _FeatureCard(f)),
                ]);
              }),
            ]),
          )),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final _Feature f;
  const _FeatureCard(this.f);
  @override
  Widget build(BuildContext context) {
    final on = context.select<AppStore, bool>((s) => s.notifyFeatures.contains(f.id));
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl),
          border: Border.all(color: f.preview ? f.color.withOpacity(0.55) : AppColors.border, width: f.preview ? 1.5 : 1),
          boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 50, height: 50, alignment: Alignment.center,
              decoration: BoxDecoration(gradient: toneGradient(f.color), borderRadius: BorderRadius.circular(16)),
              child: Text(f.emoji, style: const TextStyle(fontSize: 24))),
          const SizedBox(width: Sp.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.title, style: Fonts.display(18, height: 1.2)),
            Text(f.hindi, style: Fonts.hindi(13, color: AppColors.textSecondary)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: f.color.withOpacity(0.12), borderRadius: BorderRadius.circular(9999)),
            child: Text(f.preview ? t('upcoming.preview') : t('upcoming.soon'),
                style: Fonts.body(10, w: FontWeight.w800, color: shade(f.color, 0.1)).copyWith(letterSpacing: 0.5)),
          ),
        ]),
        const SizedBox(height: Sp.sm),
        Text(f.what, style: Fonts.body(13.5, w: FontWeight.w600, height: 1.4)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lightbulb_outline_rounded, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(child: Text(f.why, style: Fonts.body(12.5, color: AppColors.textSecondary, height: 1.35))),
        ]),
        const SizedBox(height: Sp.sm),
        Wrap(spacing: Sp.sm, runSpacing: Sp.sm, children: [
          if (f.preview) ToyButton(label: t('upcoming.tryThePreview'), size: ToySize.sm,
              onPressed: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const TranslationScreen())),
              trailing: Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textOnPrimary)),
          Pressable(
            onTap: () => context.read<AppStore>().toggleNotifyFeature(f.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: on ? f.color.withOpacity(0.12) : AppColors.background,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: on ? f.color : AppColors.border)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 16,
                    color: on ? f.color : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(on ? t('upcoming.reminderOn') : t('upcoming.remindMe'),
                    style: Fonts.body(13, w: FontWeight.w800, color: on ? shade(f.color, 0.1) : AppColors.textSecondary)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}
