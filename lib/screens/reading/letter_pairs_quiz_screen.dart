import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/models.dart';
import '../../data/reading_data.dart';
import '../../services/feedback.dart';
import '../../services/speech_service.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/quiz_common.dart';
import '../../widgets/toy_button.dart';
import '../../routes.dart';
import '../../l10n.dart';

final _rng = Random();

/// Three letters that sound alike (Triple Choice level).
const _triples = [['श', 'ष', 'स'], ['ट', 'त', 'ठ'], ['ड', 'द', 'ढ'], ['ब', 'भ', 'प'], ['ज', 'झ', 'च'], ['क', 'ख', 'ग']];

class _Q {
  final List<String> pair, hints; final int correctIndex;
  _Q(this.pair, this.hints, this.correctIndex);
}

/// The hint under a letter: the pairs list's own wording, else its sound.
String _hintFor(String letter) {
  for (final p in letterPairsData) {
    final pair = (p['pair'] as List).cast<String>();
    final i = pair.indexOf(letter);
    if (i >= 0) return (p['hints'] as List)[i] as String;
  }
  for (final l in AppData.allLetters) {
    if (l.character == letter) return '"${l.pronunciation}"';
  }
  return '';
}

/// LetterPairsQuizScreen — hear one letter of a sound-alike pair and pick it.
/// Each level sets its pairs (or a three-way choice), the number of rounds
/// and an optional timer. Letters are played slowed down so they are clear.
class LetterPairsQuizScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const LetterPairsQuizScreen({super.key, this.params = const {}});
  @override
  State<LetterPairsQuizScreen> createState() => _LetterPairsQuizScreenState();
}

class _LetterPairsQuizScreenState extends State<LetterPairsQuizScreen> {
  late final List<List<String>> _sets = _readSets();
  late final int _rounds = (widget.params['count'] as num?)?.toInt() ?? 10;
  late final int _timeLimit = (widget.params['timeLimit'] as num?)?.toInt() ?? 0;
  int round = 0, score = 0, streak = 0, timeLeft = 0, earned = 0;
  late _Q q = _gen(null);
  int? selected;
  bool? isCorrect;
  bool complete = false, confetti = false, playing = false, slow = false;
  Timer? _playT, _t, _clock;

  List<List<String>> _readSets() {
    final p = widget.params;
    if (p['mode'] == 'triple') return _triples;
    final pairs = p['pairs'];
    if (pairs is List && pairs.isNotEmpty) return [for (final x in pairs) (x as List).cast<String>()];
    return [for (final x in letterPairsData) ((x as Map)['pair'] as List).cast<String>()];
  }

  _Q _gen(_Q? prev) {
    var set = _sets[_rng.nextInt(_sets.length)];
    var idx = _rng.nextInt(set.length);
    // Avoid the very same sound twice in a row.
    if (prev != null && _sets.length * set.length > 1 && set[idx] == prev.pair[prev.correctIndex]) {
      idx = (idx + 1) % set.length;
    }
    final order = shuffled(List.generate(set.length, (i) => i));
    set = [for (final i in order) set[i]];
    final correct = order.indexOf(idx);
    return _Q(set, [for (final l in set) _hintFor(l)], correct);
  }

  @override
  void initState() {
    super.initState();
    _startClock();
    _autoPlay();
  }

  @override
  void dispose() { _playT?.cancel(); _t?.cancel(); _clock?.cancel(); stopSpeaking(); super.dispose(); }

  void _startClock() {
    _clock?.cancel();
    timeLeft = _timeLimit;
    if (_timeLimit <= 0) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || complete) return;
      setState(() => timeLeft--);
      if (timeLeft <= 0) _finish();
    });
  }

  void _autoPlay() => Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && selected == null && !complete) _play();
      });

  void _play() {
    setState(() => playing = true);
    speakLetterClear(q.pair[q.correctIndex], slow: slow);
    _playT?.cancel();
    _playT = Timer(Duration(milliseconds: slow ? 1800 : 1300), () { if (mounted) setState(() => playing = false); });
  }

  void _select(int i) {
    if (selected != null || complete) return;
    final ok = i == q.correctIndex;
    final roundAtTap = round;
    setState(() {
      selected = i; isCorrect = ok;
      if (ok) { score++; streak++; } else { streak = 0; }
    });
    ok ? hapticSuccess() : hapticError();
    _t = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || complete) return;
      if (roundAtTap < _rounds - 1) {
        setState(() { round = roundAtTap + 1; q = _gen(q); selected = null; isCorrect = null; });
        _autoPlay();
      } else {
        _finish();
      }
    });
  }

  void _finish() {
    if (complete) return;
    _clock?.cancel(); _t?.cancel();
    final st = AppData.quizStars(score, _rounds);
    setState(() { complete = true; earned = st; confetti = st >= 2; });
    final store = context.read<AppStore>();
    store.addPoints(score * 10);
    final aId = widget.params['activityId'], lvl = widget.params['levelNumber'];
    if (st > 0) {
      if (aId is String && lvl is int) {
        store.completeActivityLevel(aId, lvl, stars: st);
      } else {
        store.addStars(st);
      }
    }
  }

  void _restart() {
    setState(() { round = 0; q = _gen(null); selected = null; isCorrect = null; score = 0; streak = 0; complete = false; });
    _startClock();
    _autoPlay();
  }

  @override
  Widget build(BuildContext context) {
    if (complete) {
      final stars = earned;
      return ScreenScaffold(child: Stack(children: [
        PlainQuizResult(
          emoji: stars >= 2 ? '🎉' : '💪', stars: stars, scoreText: t('letterPairsQuiz.correct', {'score': score, 'rounds': _rounds}),
          message: stars == 3 ? t('letterPairsQuiz.perfectYourEarIsFinely')
              : stars == 2 ? t('letterPairsQuiz.greatJobAspiratedLettersAre')
              : stars == 1 ? t('letterPairsQuiz.goodStartKeepListeningClosely') : t('letterPairsQuiz.practiceMakesPerfectTryAgain'),
          onRetry: _restart, onDone: () => Navigator.of(context).maybePop(), onNext: nextLevelAction(context, widget.params),
        ),
        Positioned.fill(child: IgnorePointer(child: Confetti(visible: confetti, onComplete: () => setState(() => confetti = false)))),
      ]));
    }
    return ScreenScaffold(child: Column(children: [
      HeaderBar(title: t('letterPairsQuiz.letterPairsQuiz'), subtitle: t('letterPairsQuiz.roundOf', {'value': round + 1, 'rounds': _rounds}),
          onBack: () => Navigator.of(context).maybePop(),
          rightAction: _timeLimit > 0
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.timer_rounded, size: 16, color: timeLeft <= 10 ? AppColors.error : AppColors.success),
                  const SizedBox(width: 2),
                  Text('${timeLeft}s', style: Fonts.body(14, w: FontWeight.w800,
                      color: timeLeft <= 10 ? AppColors.error : AppColors.textPrimary)),
                ])
              : PlainScore(score)),
      HsProgressBar(progress: (round + 1) / _rounds, height: 4),
      if (streak >= 2) StreakChip(streak, goldLeft: true),
      Expanded(child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.md), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.only(bottom: Sp.lg), child: Text(t('letterPairsQuiz.listenToTheLetterAnd'),
            textAlign: TextAlign.center, style: Fonts.body(16, w: FontWeight.w500, color: AppColors.textSecondary))),
        Pressable(
          onTap: selected != null ? null : _play,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: Sp.xl, vertical: Sp.lg),
            decoration: BoxDecoration(color: playing ? AppColors.primaryDark : AppColors.primary, borderRadius: BorderRadius.circular(9999),
                boxShadow: toyShadow(AppColors.primaryDark, 6)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(playing ? Icons.graphic_eq_rounded : Icons.volume_up, size: 26, color: AppColors.textOnPrimary),
              const SizedBox(width: Sp.md),
              Text(t('letterPairsQuiz.tapToHear'), style: Fonts.body(16, w: FontWeight.w800, color: AppColors.textOnPrimary)),
            ]),
          ),
        ),
        const SizedBox(height: Sp.md),
        HearButton(
          onTap: () { final s = !slow; setState(() => slow = s); if (selected == null) { speakLetterClear(q.pair[q.correctIndex], slow: s); } },
          label: slow ? t('matchingQuiz.slowOn') : t('matchingQuiz.slow'), icon: Icons.slow_motion_video_rounded),
      ])))),
      Padding(
        padding: const EdgeInsets.fromLTRB(Sp.md, 0, Sp.md, Sp.lg),
        child: Column(children: [
          for (int i = 0; i < q.pair.length; i++) Padding(padding: const EdgeInsets.only(bottom: Sp.md), child: _card(i)),
        ]),
      ),
    ]));
  }

  Widget _card(int idx) {
    Color bg = AppColors.surface, text = AppColors.textPrimary, border = AppColors.border;
    if (selected != null) {
      if (idx == q.correctIndex) {
        bg = AppColors.success; text = AppColors.textOnPrimary; border = AppColors.success;
      } else if (selected == idx) {
        bg = AppColors.error; text = AppColors.textOnPrimary; border = AppColors.error;
      } else {
        text = AppColors.textSecondary;
      }
    }
    return Pressable(
      onTap: selected != null ? null : () => _select(idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Sp.lg, vertical: Sp.md),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Rad.xl),
            border: Border.all(color: border, width: 2), boxShadow: toyShadow(AppColors.toyShadowColor, 4)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(q.pair[idx], style: Fonts.hindi(48, color: text, height: 1.2)),
          const SizedBox(width: Sp.md),
          // Wraps on narrow phones instead of overflowing the card.
          Expanded(child: Text(q.hints[idx],
              style: Fonts.body(12, w: FontWeight.w500, color: text).copyWith(fontStyle: FontStyle.italic))),
          if (selected != null && (idx == q.correctIndex || selected == idx))
            Icon(idx == q.correctIndex ? Icons.check_circle : Icons.cancel, size: 24, color: AppColors.textOnPrimary),
        ]),
      ),
    );
  }
}
