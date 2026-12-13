import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../routes.dart';
import '../../services/speech_service.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../l10n.dart';

/// One question. Stage 1: a consonant with a matra, pick the matra. Stage 2: a
/// long word with one matra blanked out, pick the missing matra. Stage 3:
/// several letters on screen, tap the one that has a matra.
class _Q {
  final int stage;
  /// The consonant shown before the options (stage 1 only).
  final String? consonant;
  /// What the speaker says once the answer is known.
  final String say;
  /// Shown in the card above the options (stage 1 and 2), or null.
  final String? card;
  final List<String> options;
  final int answer;
  const _Q(this.stage, this.consonant, this.say, this.card, this.options, this.answer);
  bool get isSignPick => stage != 3;
}

/// Stage 1: easy, short, one matra. Stage 2: long words with tricky matras.
/// Stage 3: find the letter that has a matra among other letters.
const _quiz = <_Q>[
  _Q(1, 'क', 'का', 'का', ['ा', 'ि', 'ी', 'े'], 0),
  _Q(1, 'क', 'कि', 'कि', ['ि', 'ु', 'ा', 'ो'], 0),
  _Q(1, 'क', 'की', 'की', ['ी', 'ू', 'ि', 'े'], 0),
  _Q(1, 'क', 'कु', 'कु', ['ू', 'ु', 'ो', 'ा'], 1),
  _Q(1, 'क', 'कू', 'कू', ['ु', 'ू', 'ो', 'ी'], 1),
  _Q(2, null, 'मौसम', 'म◌सम', ['ौ', 'ो', 'ा', 'ू'], 0),
  _Q(2, null, 'मैदान', 'म◌दान', ['े', 'ै', 'ो', 'ा'], 1),
  _Q(2, null, 'कृपा', 'क◌पा', ['ु', 'ू', 'ृ', 'ि'], 2),
  _Q(2, null, 'बंदर', 'ब◌दर', ['ः', 'ं', 'ो', 'ा'], 1),
  _Q(2, null, 'दुःख', 'दु◌ख', ['ं', 'ः', 'ा', 'ो'], 1),
  _Q(3, null, 'टा', null, ['अ', 'टा', 'इ', 'ओ'], 1),
  _Q(3, null, 'गी', null, ['क', 'ख', 'गी', 'घ'], 2),
  _Q(3, null, 'कू', null, ['अ', 'उ', 'ओ', 'कू'], 3),
  _Q(3, null, 'पै', null, ['प', 'फ', 'पै', 'भ'], 2),
  _Q(3, null, 'लौ', null, ['ल', 'लौ', 'व', 'र'], 1),
];

const _stageTitles = ['matraQuiz.easyMatras', 'matraQuiz.longWordsTrickyMatras', 'matraQuiz.findTheMatra'];
const _stagePrompts = ['matraQuiz.whichMatraIsThis', 'matraQuiz.whichMatraIsMissing', 'matraQuiz.tapTheOneWithAMatra'];

/// Level 3 gives this many seconds for each question.
const _secondsPerQuestion = 10;

class MatraQuizScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const MatraQuizScreen({super.key, this.params = const {}});
  @override
  State<MatraQuizScreen> createState() => _MatraQuizScreenState();
}

class _MatraQuizScreenState extends State<MatraQuizScreen> with SingleTickerProviderStateMixin {
  /// The stage this level plays. Only its own questions are asked, so each
  /// level is a different set of five.
  late final int stage = (widget.params['stage'] as int?) ?? 1;
  late final List<_Q> questions = [for (final q in _quiz) if (q.stage == stage) q];
  /// What is new on each level: level 1 keeps the sound hint; level 2 gives no
  /// sound until the answer is in; level 3 has a clock on every question.
  bool get _soundHint => stage != 2;
  bool get _timed => stage == 3;

  int current = 0, score = 0, secondsLeft = _secondsPerQuestion;
  bool answered = false, showResults = false, timedOut = false;
  Map<int, String> states = {};
  late final AnimationController shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  Timer? _t, _clock;

  @override
  void initState() {
    super.initState();
    _startClock();
  }

  @override
  void dispose() { _t?.cancel(); _clock?.cancel(); shake.dispose(); super.dispose(); }

  /// Starts the countdown for the current question (level 3 only).
  void _startClock() {
    _clock?.cancel();
    secondsLeft = _secondsPerQuestion;
    if (!_timed) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || answered) { _clock?.cancel(); return; }
      if (secondsLeft <= 1) {
        _clock?.cancel();
        setState(() => secondsLeft = 0);
        _timeUp();
        return;
      }
      setState(() => secondsLeft--);
    });
  }

  /// The clock ran out: the answer is shown and the question counts as missed.
  Future<void> _timeUp() async {
    if (answered) return;
    final q = questions[current];
    setState(() { answered = true; timedOut = true; states = {q.answer: 'correct'}; });
    shake.forward(from: 0);
    await speakHindi(q.say);
    _t = Timer(const Duration(milliseconds: 1500), _next);
  }

  Future<void> _select(int index) async {
    if (answered) return;
    final q = questions[current];
    _clock?.cancel();
    setState(() => answered = true);
    final ok = index == q.answer;
    if (ok) {
      setState(() { states = {index: 'correct'}; score++; });
      await speakHindi(q.say);
      _t = Timer(const Duration(milliseconds: 1000), _next);
    } else {
      setState(() => states = {index: 'incorrect', q.answer: 'correct'});
      shake.forward(from: 0);
      await speakHindi(q.say);
      _t = Timer(const Duration(milliseconds: 1500), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() { states = {}; answered = false; timedOut = false; });
    if (current + 1 < questions.length) {
      setState(() => current++);
      _startClock();
    } else {
      _clock?.cancel();
      setState(() => showResults = true);
      final aId = widget.params['activityId'], lvl = widget.params['levelNumber'];
      if (stars > 0 && aId is String && lvl is int) context.read<AppStore>().completeActivityLevel(aId, lvl);
    }
  }

  int get stars {
    final p = score / questions.length * 100;
    return p >= 90 ? 3 : p >= 70 ? 2 : p >= 50 ? 1 : 0;
  }

  void _back() {
    context.read<AppStore>().addPoints(score * 10);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: showResults ? _results() : _quizBody()),
    );
  }

  Widget _results() {
    final pct = (score / questions.length * 100).round();
    final next = nextLevelAction(context, widget.params);
    return Column(children: [
      HeaderBar(title: t('matraQuiz.matraQuizResults'), onBack: _back),
      Expanded(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(Sp.lg),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: PopIn(child: ToyCard(
          radius: Rad.xl2, shadow: 6, padding: const EdgeInsets.all(Sp.xl),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int i = 0; i < 3; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
                  child: Icon(i < stars ? Icons.star : Icons.star_border, size: 48,
                      color: i < stars ? AppColors.starGold : AppColors.starEmpty)),
            ]),
            const SizedBox(height: Sp.lg),
            Text('$score', style: Fonts.display(64, color: AppColors.primary)),
            Text(t('matraQuiz.outOf', {'quizCount': questions.length}), style: Fonts.body(16, w: FontWeight.w600, color: AppColors.textSecondary)),
            const SizedBox(height: Sp.lg),
            ClipRRect(borderRadius: BorderRadius.circular(9999), child: Container(
                height: 14, color: AppColors.border, alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: pct / 100, child: Container(color: AppColors.success)))),
            const SizedBox(height: Sp.md),
            Text('$pct%', style: Fonts.display(22)),
            const SizedBox(height: Sp.lg),
            Text(pct >= 90 ? t('matraQuiz.outstandingYouMasteredTheMatras')
                : pct >= 70 ? t('matraQuiz.greatJobKeepPracticing')
                : pct >= 50 ? t('matraQuiz.goodEffortMorePracticeNeeded') : t('matraQuiz.keepLearningTryAgainSoon'),
                textAlign: TextAlign.center, style: Fonts.body(16, w: FontWeight.w500, color: AppColors.textSecondary)),
            const SizedBox(height: Sp.xl),
            if (next != null) ...[
              _bigBtn(t('common.nextLevel'), Icons.arrow_forward, true, next),
              const SizedBox(height: Sp.md),
            ],
            _bigBtn(t('common.playAgain'), Icons.refresh, next == null, () {
              setState(() {
                current = 0; score = 0; answered = false; showResults = false; states = {}; timedOut = false;
              });
              _startClock();
            }),
            const SizedBox(height: Sp.md),
            _bigBtn(t('common.backToMenu'), null, false, _back),
          ]),
        ))),
      ))),
    ]);
  }

  Widget _bigBtn(String t, IconData? icon, bool filled, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(vertical: Sp.md, horizontal: Sp.lg),
          decoration: BoxDecoration(color: filled ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9999),
              border: filled ? null : Border.all(color: AppColors.primary, width: 2),
              boxShadow: filled ? toyShadow(AppColors.primaryDark, 6) : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 20, color: AppColors.surface), const SizedBox(width: Sp.sm)],
            Text(t, style: Fonts.body(16, w: FontWeight.w800, color: filled ? AppColors.textOnPrimary : AppColors.primary)),
          ]),
        ),
      );

  /// What is new on this level, in one line.
  Widget _ruleChip() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.sm),
        decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(Rad.lg)),
        child: Text(
            _timed ? t('matraQuiz.ruleClock', {'seconds': _secondsPerQuestion})
                : _soundHint ? t('matraQuiz.ruleSoundHint') : t('matraQuiz.ruleNoSoundHint'),
            textAlign: TextAlign.center,
            style: Fonts.body(14, w: FontWeight.w700, color: AppColors.primary)),
      );

  /// Seconds left on this question (level 3); turns red in the last three.
  Widget _clockChip() {
    final c = secondsLeft <= 3 ? Palette.light.pink : AppColors.primary;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.timer_outlined, size: 18, color: c),
      const SizedBox(width: 4),
      Text(t('matraQuiz.timeLeft', {'seconds': secondsLeft}), style: Fonts.body(16, w: FontWeight.w800, color: c)),
    ]);
  }

  Widget _quizBody() {
    final q = questions[current];
    final progress = (current + 1) / questions.length;
    return Column(children: [
      HeaderBar(title: t('matraQuiz.matraQuiz'), onBack: _back),
      Expanded(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Sp.lg, Sp.md, Sp.lg, Sp.xl),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Column(children: [
          ClipRRect(borderRadius: BorderRadius.circular(9999), child: Container(
              height: 12, color: AppColors.border, alignment: Alignment.centerLeft,
              child: FractionallySizedBox(widthFactor: progress, child: Container(color: AppColors.success)))),
          const SizedBox(height: Sp.sm),
          Row(children: [
            Text('${current + 1} / ${questions.length}', style: Fonts.body(16, w: FontWeight.w700, color: AppColors.textSecondary)),
            const Spacer(),
            if (_timed) _clockChip(),
          ]),
          const SizedBox(height: Sp.sm),
          _ruleChip(),
          const SizedBox(height: Sp.xl),
          Text(t(_stageTitles[q.stage - 1]).toUpperCase(), style: Fonts.body(12, w: FontWeight.w800, color: AppColors.textSecondary).copyWith(letterSpacing: 1)),
          const SizedBox(height: Sp.sm),
          if (q.card != null) Container(
            padding: const EdgeInsets.all(Sp.lg),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(Rad.xl2),
                boxShadow: softShadow(AppColors.primary)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(q.card!, style: Fonts.hindi(56, color: AppColors.textOnPrimary)),
              if (_soundHint) ...[
                const SizedBox(width: Sp.lg),
                GestureDetector(
                  onTap: () => speakHindi(q.say),
                  child: Container(padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                      child: Icon(Icons.volume_up, size: 24, color: AppColors.primary)),
                ),
              ],
            ]),
          ),
          if (q.consonant != null) ...[
            const SizedBox(height: Sp.xl),
            Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
              Text(q.consonant!, style: Fonts.hindi(72)),
              const SizedBox(width: Sp.md),
              Padding(padding: const EdgeInsets.only(top: Sp.sm), child: Text('+', style: Fonts.display(40, color: AppColors.primary))),
            ]),
          ],
          const SizedBox(height: Sp.md),
          Text(t(_stagePrompts[q.stage - 1]), textAlign: TextAlign.center,
              style: Fonts.body(18, w: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: Sp.xl),
          AnimatedBuilder(
            animation: shake,
            builder: (_, child) => Transform.translate(
                offset: Offset(shake.isAnimating ? (shake.value < 0.5 ? -10 * (1 - shake.value * 2) : 10 * ((shake.value - 0.5) * 2) * (1 - shake.value)) : 0, 0),
                child: child),
            child: Wrap(alignment: WrapAlignment.center, spacing: Sp.lg, runSpacing: Sp.lg, children: [
              for (int i = 0; i < q.options.length; i++) _option(q.options[i], i),
            ]),
          ),
          if (answered) Padding(padding: const EdgeInsets.only(top: Sp.lg), child: Text(
              timedOut ? t('matraQuiz.timesUp')
                  : states.values.contains('incorrect') ? t('matraQuiz.notQuiteRightTryAgain') : t('matraQuiz.correctWellDone'),
              style: Fonts.body(16, w: FontWeight.w800))),
        ])),
      ))),
    ]);
  }

  Widget _option(String m, int i) {
    final st = states[i] ?? 'neutral';
    Color bg = AppColors.surface, border = AppColors.border, shadow = AppColors.toyShadowColor;
    if (st == 'correct') { bg = AppColors.success; border = AppColors.success; shadow = const Color(0xFF3A9E6C); }
    if (st == 'incorrect') { bg = Palette.light.pink; border = Palette.light.pink; shadow = const Color(0xFFC24E76); }
    return GestureDetector(
      onTap: answered ? null : () => _select(i),
      child: Opacity(
        opacity: 1,
        child: Container(
          width: 84, height: 84, alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Rad.xl),
              border: Border.all(color: border), boxShadow: toyShadow(shadow, 4)),
          child: Text(m, style: Fonts.hindi(36)),
        ),
      ),
    );
  }
}
