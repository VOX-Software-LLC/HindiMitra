import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../../data/reading_data.dart';
import '../../data/word_bank.dart';
import '../../services/speech_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../matra/matra_text.dart';
import '../../l10n.dart';

class MatraScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const MatraScreen({super.key, this.params = const {}});
  @override
  State<MatraScreen> createState() => _MatraScreenState();
}

class _MatraScreenState extends State<MatraScreen> {
  late Matra selected = AppData.matras.first;
  static final _accents = [Palette.light.purple, Palette.light.green, Palette.light.sky, Palette.light.pink, Palette.light.sunny];

  @override
  Widget build(BuildContext context) {
    final combos = _realCombos(selected);
    final examples = AppData.matraExamples[selected.id] ?? [];
    Widget label(String t) => Padding(
        padding: const EdgeInsets.only(top: Sp.lg, bottom: Sp.sm), child: Text(t, style: Fonts.display(18)));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          HeaderBar(title: t('matra.matraPractice'), subtitle: t('matra.maatraaAbhyaasa'), onBack: () => Navigator.of(context).maybePop()),
          Expanded(child: screenScroll(
            padding: const EdgeInsets.all(Sp.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              label(t('matra.selectAMatra')),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: Sp.xs, bottom: Sp.md),
                child: Row(children: [
                  for (int i = 0; i < AppData.matras.length; i++) ...[
                    if (i > 0) const SizedBox(width: Sp.sm),
                    _chip(AppData.matras[i], _accents[i % _accents.length]),
                  ],
                ]),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Container(
                  key: ValueKey(selected.id),
                  width: double.infinity, padding: const EdgeInsets.all(Sp.lg),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(Rad.xl2),
                      boxShadow: softShadow(AppColors.primary)),
                  child: Row(children: [
                    Column(children: [
                      Text(selected.symbol, style: Fonts.hindi(72, color: AppColors.textOnPrimary, height: 88 / 72)),
                      Text('from ${selected.vowelBase}', style: Fonts.body(12, w: FontWeight.w600, color: AppColors.textOnPrimary.withOpacity(0.85))),
                    ]),
                    const SizedBox(width: Sp.lg),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(selected.name, style: Fonts.display(18, color: AppColors.textOnPrimary)),
                      Padding(padding: const EdgeInsets.only(bottom: Sp.sm),
                          child: Text(selected.anchor.isEmpty ? selected.pronunciation : MT.soundsLike(selected.anchor),
                              style: Fonts.body(16, w: FontWeight.w600, color: AppColors.textOnPrimary.withOpacity(0.9)))),
                      GestureDetector(
                        onTap: () => speakHindi(selected.vowelBase, rate: 0.6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: 6),
                          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(9999),
                              boxShadow: toyShadow(AppColors.toyShadowColor, 3)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.volume_up, size: 18, color: AppColors.primary),
                            const SizedBox(width: Sp.xs),
                            Text(t('matra.listen'), style: Fonts.body(12, w: FontWeight.w800, color: AppColors.primary)),
                          ]),
                        ),
                      ),
                    ])),
                  ]),
                ),
              ),
              if (selected.hinglish.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: Sp.md),
                child: ToyCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('📍 ${MT.placeHint(selected.symbol, selected.position)}', style: Fonts.body(15, w: FontWeight.w700)),
                  const SizedBox(height: Sp.xs),
                  Text('🔤 ${MT.hinglishTip}: ${selected.hinglish}',
                      style: Fonts.body(14, w: FontWeight.w500, color: AppColors.textSecondary)),
                ])),
              ),
              label(t('matra.consonant', {'symbol': selected.symbol})),
              Wrap(spacing: Sp.sm, runSpacing: Sp.sm + 4, children: [for (final c in combos) _combo(c)]),
              if (examples.isNotEmpty) ...[
                label(t('matra.exampleWords')),
                for (final ex in examples)
                  GestureDetector(
                    onTap: () => speakHindi(ex['word']!, rate: 0.7),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: Sp.sm + 4), padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl),
                          border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ex['word']!, style: Fonts.hindi(28, height: 40 / 28)),
                          Text(ex['meaning']!, style: Fonts.body(16, w: FontWeight.w600, color: AppColors.textSecondary)),
                        ])),
                        Icon(Icons.volume_up_outlined, size: 20, color: AppColors.primary),
                      ]),
                    ),
                  ),
              ],
              const SizedBox(height: Sp.xxl * 2),
            ]),
          )),
        ]),
      ),
    );
  }

  Widget _chip(Matra m, Color accent) {
    final active = selected.id == m.id;
    return GestureDetector(
      onTap: () => setState(() => selected = m),
      child: Container(
        constraints: const BoxConstraints(minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: Sp.sm),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : accent.withOpacity(0.1),
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: active ? AppColors.primary : accent.withOpacity(0.33), width: 2),
          boxShadow: active ? toyShadow(AppColors.primaryDark, 4) : null),
        child: Column(children: [
          Text(m.symbol.isEmpty ? '(none)' : m.symbol,
              style: Fonts.hindi(28, color: active ? AppColors.textOnPrimary : accent, height: 36 / 28)),
          Padding(padding: const EdgeInsets.only(top: 2),
              child: Text(m.romanized, style: Fonts.body(10, w: FontWeight.w800,
                  color: active ? AppColors.textOnPrimary.withOpacity(0.9) : AppColors.textSecondary))),
        ]),
      ),
    );
  }

  /// Up to 10 consonant + matra syllables that appear in real words (from
  /// every consonant, common ones first), topped up with the usual set.
  static List<MatraCombination> _realCombos(Matra m) {
    final out = <MatraCombination>[];
    for (final l in AppData.consonants) {
      if (out.length >= 10) break;
      final syl = l.character + m.symbol;
      if (_wordWith(syl) == null) continue;
      final rom = l.romanized.endsWith('a') ? l.romanized.substring(0, l.romanized.length - 1) : l.romanized;
      out.add(MatraCombination('${m.id}-${l.id}', l.character, m.symbol, syl, rom + m.romanized));
    }
    for (final c in AppData.combinationsFor(m.id)) {
      if (out.length >= 10) break;
      if (!out.any((o) => o.combined == c.combined)) out.add(c);
    }
    return out;
  }

  /// Real words the app already teaches, to show each syllable inside a word.
  static final List<(String, String)> _realWords = [
    for (final w in practiceWords) (w.word, w.meaning),
    for (final list in AppData.matraExamples.values) for (final e in list) (e['word']!, e['meaning']!),
    for (final c in vocabCategoriesData) for (final w in (c as Map)['words'] as List) ('${w['hindi']}', '${w['english']}'),
    for (final w in wordSpeedData) ('${(w as Map)['hindi']}', '${w['english']}'),
    for (final l in AppData.allLetters) (l.exampleWord, l.exampleMeaning),
  ];

  /// A real word containing [syllable] as a whole block (not followed by
  /// another sign that would change it), or null.
  static (String, String)? _wordWith(String syllable) {
    const marks = 'ािीुूृेैोौंँः़्';
    for (final w in _realWords) {
      final i = w.$1.indexOf(syllable);
      if (i < 0) continue;
      final after = i + syllable.length;
      if (after < w.$1.length && marks.contains(w.$1[after])) continue;
      return w;
    }
    return null;
  }

  Widget _combo(MatraCombination c) {
    final real = _wordWith(c.combined);
    // Every Devanagari glyph at one size on one baseline, so their header
    // lines (शिरोरेखा) line up.
    final h = Fonts.hindi(24, height: 1.4);
    return GestureDetector(
      onTap: () => speakHindi(real?.$1 ?? c.combined, rate: 0.6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Sp.sm, horizontal: Sp.md),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl),
            border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic, children: [
            Text(c.consonant, style: h),
            Text('  +  ', style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary)),
            Text(c.matra, style: h.copyWith(color: AppColors.primaryDark)),
            Text('  =  ', style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary)),
            Text(c.combined, style: h.copyWith(color: AppColors.primaryDark)),
            const SizedBox(width: 6),
            Text(c.romanized, style: Fonts.body(12, w: FontWeight.w600, color: AppColors.textSecondary)),
          ]),
          if (real != null) Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic, children: [
            Text(real.$1, style: Fonts.hindi(20, color: AppColors.textPrimary, height: 1.4)),
            const SizedBox(width: 6),
            Text(real.$2, style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(width: 4),
            Icon(Icons.volume_down, size: 14, color: AppColors.textSecondary),
          ]),
        ]),
      ),
    );
  }
}
