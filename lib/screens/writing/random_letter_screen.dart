import 'dart:math';
import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../../services/feedback.dart';
import '../../services/practice_scoring.dart';
import '../../services/stroke_evaluator.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/draw_canvas.dart';
import '../../util/num_ext.dart';
import '../../l10n.dart';

/// Practice: one random letter at a time, vowels or consonants. No guide, no
/// trace and no sound hint: the learner writes it from memory. Marks here are
/// generous (see practice_scoring.dart) and nothing is saved to progress.
class RandomLetterScreen extends StatefulWidget {
  const RandomLetterScreen({super.key});
  @override
  State<RandomLetterScreen> createState() => _RandomLetterScreenState();
}

class _RandomLetterScreenState extends State<RandomLetterScreen> {
  bool vowels = true;
  final _rng = Random();
  final draw = DrawController();
  double size = 350;
  late HindiLetter letter;
  EvaluationResult? result;
  int accuracy = 0, stars = 0, written = 0;

  @override
  void initState() {
    super.initState();
    letter = _pick(null);
  }

  @override
  void dispose() { draw.dispose(); super.dispose(); }

  List<HindiLetter> get _pool => vowels ? AppData.vowels : AppData.consonants;

  /// A random letter, never [avoidId] (the one just shown).
  HindiLetter _pick(String? avoidId) {
    final pool = _pool;
    HindiLetter next;
    do {
      next = pool[_rng.nextInt(pool.length)];
    } while (pool.length > 1 && next.id == avoidId);
    return next;
  }

  void _switch(bool toVowels) {
    if (toVowels == vowels) return;
    setState(() { vowels = toVowels; result = null; letter = _pick(null); });
    draw.locked = false; draw.clear();
  }

  void _submit() {
    if (draw.isEmpty) return;
    final r = evaluateStrokes(draw.strokes, letter.id, size);
    final acc = practiceAccuracy(r);
    setState(() {
      result = r; accuracy = acc; stars = practiceStars(acc); written++;
    });
    draw.locked = true;
    stars >= 2 ? hapticSuccess() : hapticMedium();
  }

  void _next() {
    setState(() { letter = _pick(letter.id); result = null; });
    draw.locked = false; draw.clear();
  }

  @override
  Widget build(BuildContext context) {
    size = (MediaQuery.of(context).size.width - Sp.md * 2).clampD(200.0, 350.0);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(bottom: false, child: Column(children: [
        HeaderBar(title: t('randomLetter.randomLetter'), subtitle: t('randomLetter.written', {'count': written}),
            onBack: () => Navigator.of(context).maybePop()),
        Padding(
          padding: const EdgeInsets.fromLTRB(Sp.md, 0, Sp.md, Sp.sm),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 3)),
            child: Row(children: [
              _seg(true, '🅰️', t('randomLetter.vowels'), AppColors.primary),
              _seg(false, '🔤', t('randomLetter.consonants'), const Color(0xFF13A89E)),
            ]),
          ))),
        ),
        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.all(Sp.md),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480),
              child: result == null ? _drawing() : PopIn(key: ValueKey('${letter.id}$written'), child: _result()))),
        )),
      ])),
    );
  }

  Widget _seg(bool isVowels, String emoji, String label, Color c) {
    final on = vowels == isVowels;
    return Expanded(child: GestureDetector(
      onTap: () => _switch(isVowels),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(gradient: on ? toneGradient(c) : null, borderRadius: BorderRadius.circular(9999),
            boxShadow: on ? toyShadow(shade(c), 3) : null),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 6),
          Text(label, style: Fonts.body(15, w: on ? FontWeight.w800 : FontWeight.w700,
              color: on ? Colors.white : AppColors.textSecondary)),
        ]),
      ),
    ));
  }

  Widget _drawing() => Column(children: [
        ToyCard(padding: const EdgeInsets.all(Sp.md), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(t('randomLetter.writeThis'), style: Fonts.body(16, w: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(width: Sp.md),
          Text(letter.character, style: Fonts.hindi(64, color: AppColors.primary, height: 1.2)),
        ])),
        const SizedBox(height: Sp.md),
        SimpleCanvas(controller: draw, size: size, radius: Rad.lg),
        const SizedBox(height: Sp.md),
        AnimatedBuilder(animation: draw, builder: (_, __) {
          final empty = draw.isEmpty;
          return Row(children: [
            Expanded(child: ResultButton(label: t('common.undo'), icon: Icons.undo, filled: false, onTap: empty ? null : draw.undo)),
            const SizedBox(width: Sp.sm),
            Expanded(child: ResultButton(label: t('common.clear'), icon: Icons.delete_outline, filled: false, color: AppColors.error,
                onTap: empty ? null : draw.clear)),
            const SizedBox(width: Sp.sm),
            Expanded(child: ResultButton(label: t('common.submit'), icon: Icons.check_circle, color: AppColors.success,
                onTap: empty ? null : _submit)),
          ]);
        }),
      ]);

  Widget _result() {
    final ok = stars >= 2;
    return Column(children: [
      Container(
        width: double.infinity, padding: const EdgeInsets.all(Sp.lg),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl),
            border: Border.all(color: ok ? AppColors.success : AppColors.border, width: 2),
            boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
        child: Column(children: [
          Text(t('randomLetter.itWas'), style: Fonts.body(14, w: FontWeight.w700, color: AppColors.textSecondary)),
          Text(letter.character, style: Fonts.hindi(56, color: AppColors.primary, height: 1.2)),
          Text(ok ? t('randomLetter.nicework') : t('randomLetter.goodTry'),
              style: Fonts.display(22, color: ok ? AppColors.success : AppColors.primaryDark)),
          StarRating(stars: stars, size: 36),
          Text(t('randomLetter.match', {'accuracy': accuracy}),
              style: Fonts.body(15, w: FontWeight.w800, color: AppColors.textSecondary)),
        ]),
      ),
      const SizedBox(height: Sp.lg),
      ResultButton(label: t('randomLetter.nextLetter'), icon: Icons.arrow_forward, onTap: _next),
    ]);
  }
}
