import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/speech_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/quiz_common.dart';
import '../../util/num_ext.dart';
import '../../l10n.dart';

class _Syl {
  final String text, romanized;
  const _Syl(this.text, this.romanized);
}

class _Word {
  final String word, meaning, difficulty;
  final List<_Syl> syllables;
  const _Word(this.word, this.meaning, this.syllables, this.difficulty);
}

const _words = <_Word>[
  _Word('कमल', 'Lotus', [_Syl('क', 'ka'), _Syl('म', 'ma'), _Syl('ल', 'la')], 'easy'),
  _Word('नमक', 'Salt', [_Syl('न', 'na'), _Syl('म', 'ma'), _Syl('क', 'ka')], 'easy'),
  _Word('घर', 'House', [_Syl('घ', 'gha'), _Syl('र', 'ra')], 'easy'),
  _Word('पानी', 'Water', [_Syl('पा', 'paa'), _Syl('नी', 'nee')], 'easy'),
  _Word('खरगोश', 'Rabbit', [_Syl('ख', 'kha'), _Syl('र', 'ra'), _Syl('गो', 'go'), _Syl('श', 'sha')], 'medium'),
  _Word('तरबूज', 'Watermelon', [_Syl('त', 'ta'), _Syl('र', 'ra'), _Syl('बू', 'boo'), _Syl('ज', 'ja')], 'medium'),
  _Word('किताब', 'Book', [_Syl('कि', 'ki'), _Syl('ता', 'taa'), _Syl('ब', 'ba')], 'medium'),
  _Word('सपेरा', 'Snake charmer', [_Syl('स', 'sa'), _Syl('पे', 'pe'), _Syl('रा', 'raa')], 'medium'),
  _Word('हाथी', 'Elephant', [_Syl('हा', 'haa'), _Syl('थी', 'thee')], 'easy'),
  _Word('मछली', 'Fish', [_Syl('म', 'ma'), _Syl('छ', 'chha'), _Syl('ली', 'lee')], 'medium'),
  _Word('तितली', 'Butterfly', [_Syl('ति', 'ti'), _Syl('त', 'ta'), _Syl('ली', 'lee')], 'medium'),
  _Word('चम्मच', 'Spoon', [_Syl('च', 'cha'), _Syl('म्म', 'mma'), _Syl('च', 'cha')], 'hard'),
];

/// WordReadingScreen.tsx — tap syllables, play the full word, reveal the meaning.
class WordReadingScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const WordReadingScreen({super.key, this.params = const {}});
  @override
  State<WordReadingScreen> createState() => _WordReadingScreenState();
}

class _WordReadingScreenState extends State<WordReadingScreen> {
  int idx = 0;
  int? active;
  Set<int> revealed = {};
  bool showMeaning = false;
  Timer? _iv, _clear;

  @override
  void dispose() { _iv?.cancel(); _clear?.cancel(); super.dispose(); }

  _Word get word => _words[idx.clampI(0, _words.length - 1)];

  void _tap(int i) {
    setState(() { active = i; revealed = {...revealed, i}; });
    speakHindi(word.syllables[i].text, rate: 0.6);
    _clear?.cancel();
    _clear = Timer(const Duration(milliseconds: 600), () { if (mounted) setState(() => active = null); });
  }

  void _playWord() {
    final w = word;
    speakSyllables(w.syllables.map((s) => s.text).toList(), delayMs: 600);
    int i = 0;
    _iv?.cancel();
    _iv = Timer.periodic(syllableGap(delayMs: 600), (t) {
      if (!mounted) { t.cancel(); return; }
      if (i < w.syllables.length) {
        final cur = i;
        setState(() { active = cur; revealed = {...revealed, cur}; });
        i++;
      } else {
        setState(() => active = null);
        t.cancel();
        Timer(const Duration(milliseconds: 300), () => speakHindi(w.word, rate: 0.8));
      }
    });
  }

  void _go(int d) {
    final n = idx + d;
    if (n < 0 || n >= _words.length) return;
    _iv?.cancel();
    setState(() { idx = n; active = null; revealed = {}; showMeaning = false; });
  }

  @override
  Widget build(BuildContext context) {
    final w = word;
    final all = revealed.length == w.syllables.length;
    final accents = [Palette.light.purple, Palette.light.green, Palette.light.sky, Palette.light.pink, Palette.light.sunny];
    final diffColor = w.difficulty == 'easy' ? AppColors.success : w.difficulty == 'medium' ? AppColors.warning : AppColors.error;

    return ScreenScaffold(child: Column(children: [
      HeaderBar(title: t('wordReading.wordReading'), subtitle: t('wordReading.shabdaPadhnaa'), onBack: () => Navigator.of(context).maybePop()),
      HsProgressBar(progress: (idx + 1) / _words.length, height: 4),
      Expanded(child: screenScroll(
        padding: const EdgeInsets.all(Sp.md),
        child: Column(children: [
          Container(
            key: ValueKey(idx), width: double.infinity,
            margin: const EdgeInsets.only(bottom: Sp.lg),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl2),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(color: AppColors.toyShadowColor.withOpacity(0.18), blurRadius: 22, offset: const Offset(0, 10)),
                  ...toyShadow(AppColors.toyShadowColor, 4),
                ]),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              // Header: the whole word, its syllables in their colours.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.lg),
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [AppColors.readingModule.withOpacity(0.16), AppColors.readingModule.withOpacity(0.04)])),
                child: Column(children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.xs),
                      decoration: BoxDecoration(color: diffColor.withOpacity(0.16), borderRadius: BorderRadius.circular(9999),
                          border: Border.all(color: diffColor.withOpacity(0.4))),
                      child: Text(switch (w.difficulty) { 'easy' => t('wordReading.easy'), 'medium' => t('wordReading.medium'), _ => t('wordReading.hard') },style: Fonts.body(11.5, w: FontWeight.w800, color: AppColors.textPrimary)
                          .copyWith(letterSpacing: 0.6)),
                    ),
                    const Spacer(),
                    Text('${idx + 1} / ${_words.length}', style: Fonts.body(12, w: FontWeight.w800, color: AppColors.textSecondary)),
                  ]),
                  const SizedBox(height: Sp.sm),
                  GestureDetector(
                    onTap: () => speakHindi(w.word, rate: 0.6),
                    child: FittedBox(child: Text.rich(TextSpan(children: [
                      for (int i = 0; i < w.syllables.length; i++) TextSpan(text: w.syllables[i].text, style: Fonts.hindi(60,
                          height: 1.25, color: active == i ? accents[i % accents.length] : revealed.contains(i)
                              ? shade(accents[i % accents.length], 0.15) : AppColors.textPrimary)),
                    ]))),
                  ),
                  Text(tn('wordReading.syllables', w.syllables.length),
                      style: Fonts.body(12.5, w: FontWeight.w700, color: AppColors.textSecondary)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Sp.md, Sp.lg, Sp.md, Sp.lg),
                child: Column(children: [
                  Text(t('wordReading.tapEachSyllableToHear'), textAlign: TextAlign.center,
                      style: Fonts.body(14, w: FontWeight.w700, color: AppColors.textSecondary)),
                  const SizedBox(height: Sp.md),
                  Wrap(spacing: Sp.sm, runSpacing: Sp.sm, alignment: WrapAlignment.center, children: [
                    for (int i = 0; i < w.syllables.length; i++) _syllable(i, w.syllables[i], accents[i % accents.length]),
                  ]),
                  const SizedBox(height: Sp.lg),
                  GestureDetector(
                    onTap: _playWord,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: Sp.sm + 4),
                      decoration: BoxDecoration(gradient: toneGradient(AppColors.primary), borderRadius: BorderRadius.circular(9999),
                          boxShadow: toyShadow(AppColors.primaryDark, 4)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.play_circle_fill, size: 26, color: AppColors.textOnPrimary), const SizedBox(width: Sp.sm),
                        Flexible(child: Text(t('wordReading.playFullWord'), maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: Fonts.body(15, w: FontWeight.w800, color: AppColors.textOnPrimary))),
                      ]),
                    ),
                  ),
                  const SizedBox(height: Sp.md),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: !all
                        ? Text(t('wordReading.hearEverySyllable'), key: const ValueKey('wait'), textAlign: TextAlign.center,
                            style: Fonts.body(12.5, w: FontWeight.w700, color: AppColors.textMuted))
                        : GestureDetector(
                            key: ValueKey(showMeaning),
                            onTap: showMeaning ? null : () => setState(() => showMeaning = true),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: Sp.md, horizontal: Sp.lg),
                              decoration: BoxDecoration(
                                color: showMeaning ? AppColors.readingModule.withOpacity(0.10) : AppColors.surface,
                                borderRadius: BorderRadius.circular(Rad.lg),
                                border: Border.all(color: AppColors.readingModule.withOpacity(0.5), width: 2)),
                              child: showMeaning
                                  ? Column(children: [
                                      Text(t('wordReading.meaning'), style: Fonts.body(11.5, w: FontWeight.w800,
                                          color: AppColors.textSecondary).copyWith(letterSpacing: 1)),
                                      const SizedBox(height: 2),
                                      Text(w.meaning, textAlign: TextAlign.center, style: Fonts.display(24, color: AppColors.readingModule)),
                                    ])
                                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Icon(Icons.visibility_rounded, size: 18, color: AppColors.readingModule), const SizedBox(width: 6),
                                      Flexible(child: Text(t('wordReading.tapToRevealMeaning'), textAlign: TextAlign.center,
                                          style: Fonts.body(15, w: FontWeight.w800, color: AppColors.readingModule))),
                                    ]),
                            ),
                          ),
                  ),
                ]),
              ),
            ]),
          ),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: idx == 0 ? null : () => _go(-1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Sp.md),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9999), border: Border.all(color: AppColors.primary, width: 2)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.chevron_left, size: 24, color: idx > 0 ? AppColors.primary : AppColors.disabled),
                  Text(t('wordReading.previous'), style: Fonts.body(16, w: FontWeight.w800, color: idx == 0 ? AppColors.disabled : AppColors.primary)),
                ]),
              ),
            )),
            const SizedBox(width: Sp.md),
            Expanded(child: GestureDetector(
              onTap: idx >= _words.length - 1 ? null : () => _go(1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Sp.md),
                decoration: BoxDecoration(gradient: toneGradient(AppColors.primary), borderRadius: BorderRadius.circular(9999),
                    border: Border.all(color: AppColors.primary, width: 2), boxShadow: toyShadow(AppColors.primaryDark, 6)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(t('wordReading.nextWord'), style: Fonts.body(16, w: FontWeight.w800, color: AppColors.textOnPrimary)),
                  const Icon(Icons.chevron_right, size: 24, color: Colors.white),
                ]),
              ),
            )),
          ]),
        ]),
      )),
    ]));
  }

  Widget _syllable(int i, _Syl s, Color accent) {
    final isActive = active == i, isRev = revealed.contains(i);
    return GestureDetector(
      onTap: () => _tap(i),
      child: AnimatedScale(
        scale: isActive ? 1.1 : 1, duration: const Duration(milliseconds: 150),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minWidth: 76),
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.sm),
          decoration: BoxDecoration(
            gradient: isActive ? toneGradient(accent) : null,
            // Opaque tints: a see-through fill would show the shadow beneath.
            color: isActive ? null : isRev ? Color.alphaBlend(accent.withOpacity(0.14), AppColors.surface) : AppColors.surface,
            borderRadius: BorderRadius.circular(Rad.lg),
            border: Border.all(color: isRev || isActive ? accent : AppColors.border, width: 2),
            boxShadow: toyShadow(isActive || isRev ? shade(accent, 0.2) : AppColors.toyShadowColor, 3)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${i + 1}', style: Fonts.body(10.5, w: FontWeight.w800,
                color: isActive ? Colors.white.withOpacity(0.85) : AppColors.textMuted)),
            Text(s.text, style: Fonts.hindi(38, color: isActive ? Colors.white : AppColors.textPrimary, height: 46 / 38)),
            Text(isRev ? s.romanized : '·', style: Fonts.body(12, w: FontWeight.w800,
                color: isActive ? Colors.white : isRev ? shade(accent, 0.1) : AppColors.textMuted).copyWith(letterSpacing: 0.4)),
          ]),
        ),
      ),
    );
  }
}
