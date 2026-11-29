import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/letter_examples.dart';
import '../../data/models.dart';
import '../../services/feedback.dart';
import '../../services/speech_service.dart';
import '../../store/app_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/example_card.dart';
import '../../widgets/quiz_common.dart';
import '../../widgets/toy_button.dart';
import '../../l10n.dart';

/// How a question is asked.
/// see — show the letter, pick its sound.
/// listen — hear the letter, pick the letter.
/// reverse — show the sound in English letters, pick the letter.
/// picture — show the example word's picture, pick the letter it starts with.
enum _Mode { see, listen, reverse, picture }

_Mode _modeOf(String s) => switch (s) {
      'listen' => _Mode.listen, 'reverse' => _Mode.reverse, 'picture' => _Mode.picture, _ => _Mode.see,
    };

/// Letters that look alike — used as the wrong answers on look-alike levels.
const _lookAlikes = [
  ['c04', 'c19'], ['c24', 'c25', 'c26'], ['c23', 'c29', 'c01'], ['c21', 'c31', 'c22'], ['c13', 'c05'],
  ['c18', 'c14', 'c12', 'c11'], ['c02', 'c27', 'c29'], ['c17', 'c26', 'c19'], ['c10', 'c08'],
  ['v03', 'v04'], ['v05', 'v06'], ['v08', 'v09'], ['v10', 'v11'], ['v01', 'v02'], ['c30', 'c32'],
  ['c06', 'c08'], ['c20', 'c16', 'c28'], ['c15', 'c03'],
];

/// Letters whose example word does not start with them (अङ्ग, ज्ञान, बाण, दुःख).
const _noPicture = {'c05', 'c10', 'c15', 'v13'};

/// A level's rules, read from its params in reading_activities.json.
class _Cfg {
  final List<HindiLetter> pool;
  final List<_Mode> modes;
  final int choices, count, timeLimit, lives, streakTarget;
  final bool lookAlike, pictureHint;
  _Cfg(this.pool, this.modes, this.choices, this.count, this.timeLimit, this.lives, this.streakTarget,
      this.lookAlike, this.pictureHint);

  factory _Cfg.from(Map<String, dynamic> p) {
    var poolName = p['pool'] as String?;
    if (poolName == 'confusing') poolName = 'confusing_pairs';
    final ids = poolName == 'consonants'
        ? [for (final l in AppData.consonants) l.id]
        : AppData.poolIds(poolName);
    final pool = [for (final l in AppData.allLetters) if (ids.contains(l.id)) l];
    final modes = [
      for (final m in (p['modes'] as List? ?? [p['reverse'] == true ? 'reverse' : (p['mode'] ?? 'see')])) _modeOf('$m'),
    ];
    int n(String k, int d) => (p[k] as num?)?.toInt() ?? d;
    return _Cfg(pool.isEmpty ? AppData.allLetters : pool, modes.isEmpty ? [_Mode.see] : modes,
        n('choices', 4).clamp(2, 6), n('count', 10), n('timeLimit', 0), n('lives', 0), n('streakTarget', 0),
        p['lookAlike'] == true || poolName == 'confusing_pairs', p['pictureHint'] == true);
  }
}

class _Q {
  final _Mode mode; final HindiLetter answer; final List<HindiLetter> options;
  _Q(this.mode, this.answer, this.options);
}

final _rng = Random();

/// Letter Quiz: every level plays by its own rules — choices, letter pool,
/// question style (see / listen / reverse / picture), look-alike wrong
/// answers, a timer, lives or a streak goal.
class MatchingQuizScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const MatchingQuizScreen({super.key, this.params = const {}});
  @override
  State<MatchingQuizScreen> createState() => _MatchingQuizScreenState();
}

class _MatchingQuizScreenState extends State<MatchingQuizScreen> {
  late Map<String, dynamic> params = widget.params;
  late _Cfg cfg;
  final List<HindiLetter> _deck = [];
  late _Q q;
  /// One entry per answered question: true = right.
  final List<bool> answers = [];
  int streak = 0, bestStreak = 0, points = 0, lives = 0, timeLeft = 0;
  String? selected;
  bool complete = false, confetti = false, slow = false;
  int earnedStars = 0, previousBest = 0;
  String endReason = 'done'; // done | time | lives
  Timer? _clock, _next;

  int get correct => answers.where((a) => a).length;
  bool get timed => cfg.timeLimit > 0;
  bool get streakMode => cfg.streakTarget > 0;
  String? get _activityId => params['activityId'] is String ? params['activityId'] as String : null;
  int? get _level => params['levelNumber'] is int ? params['levelNumber'] as int : null;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() { _clock?.cancel(); _next?.cancel(); stopSpeaking(); super.dispose(); }

  void _start() {
    _clock?.cancel(); _next?.cancel();
    cfg = _Cfg.from(params);
    _deck.clear(); answers.clear();
    streak = 0; bestStreak = 0; points = 0; selected = null; complete = false; confetti = false;
    lives = cfg.lives; timeLeft = cfg.timeLimit; endReason = 'done';
    final aId = _activityId, lvl = _level;
    previousBest = aId != null && lvl != null ? (context.read<AppStore>().activityLevelStars['$aId#$lvl'] ?? 0) : 0;
    q = _makeQuestion(null);
    if (timed) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || complete) return;
        setState(() => timeLeft--);
        if (timeLeft <= 0) _finish('time');
      });
    }
    _autoPlay();
  }

  HindiLetter _draw(HindiLetter? prev) {
    if (_deck.isEmpty) _deck.addAll(AppData.deck(cfg.pool, cfg.pool.length));
    var l = _deck.removeAt(0);
    if (prev != null && l.id == prev.id && _deck.isNotEmpty) { _deck.add(l); l = _deck.removeAt(0); }
    return l;
  }

  _Q _makeQuestion(HindiLetter? prev) {
    final answer = _draw(prev);
    var mode = cfg.modes[_rng.nextInt(cfg.modes.length)];
    if (mode == _Mode.picture && _noPicture.contains(answer.id)) mode = _Mode.see;
    return _Q(mode, answer, _options(answer, mode));
  }

  /// The answer plus [cfg.choices] - 1 wrong answers: look-alikes first on
  /// tricky levels, then letters of the same kind (vowel / consonant), never
  /// two options that read the same in English letters.
  List<HindiLetter> _options(HindiLetter answer, _Mode mode) {
    final picked = <HindiLetter>[answer];
    bool ok(HindiLetter l) =>
        !picked.any((p) => p.id == l.id || p.romanized == l.romanized) &&
        (mode != _Mode.picture || !picked.any((p) => p.exampleMeaning == l.exampleMeaning ||
            exampleFor(p.id).emoji == exampleFor(l.id).emoji));
    void take(Iterable<HindiLetter> from) {
      for (final l in shuffled(from)) {
        if (picked.length >= cfg.choices) return;
        if (ok(l)) picked.add(l);
      }
    }
    if (cfg.lookAlike) {
      final ids = {for (final g in _lookAlikes) if (g.contains(answer.id)) ...g};
      take(AppData.allLetters.where((l) => ids.contains(l.id)));
    }
    take(cfg.pool.where((l) => l.isVowel == answer.isVowel));
    take(AppData.allLetters.where((l) => l.isVowel == answer.isVowel));
    take(AppData.allLetters);
    return shuffled(picked);
  }

  void _autoPlay() {
    if (q.mode != _Mode.listen) return;
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted && selected == null && !complete) speakLetterClear(q.answer.character, slow: slow);
    });
  }

  void _select(HindiLetter opt) {
    if (selected != null || complete) return;
    final ok = opt.id == q.answer.id;
    setState(() {
      selected = opt.id;
      answers.add(ok);
      if (ok) {
        streak++;
        bestStreak = max(bestStreak, streak);
        points += 10 + (streak >= 5 ? 10 : streak >= 3 ? 5 : 0);
      } else {
        streak = 0;
        if (cfg.lives > 0) lives--;
      }
    });
    ok ? hapticSuccess() : hapticError();
    // Hear the right letter once more so the sound sticks.
    speakLetterClear(q.answer.character);
    if (streakMode && streak >= cfg.streakTarget) { _later(() => _finish('done')); return; }
    if (cfg.lives > 0 && lives <= 0) { _later(() => _finish('lives')); return; }
    if (timed) _later(_advance);
  }

  void _later(VoidCallback f) {
    _next?.cancel();
    _next = Timer(const Duration(milliseconds: 1100), () { if (mounted) f(); });
  }

  void _advance() {
    _next?.cancel();
    if (complete) return;
    if (!streakMode && answers.length >= cfg.count) { _finish('done'); return; }
    setState(() { q = _makeQuestion(q.answer); selected = null; });
    _autoPlay();
  }

  void _finish(String reason) {
    if (complete) return;
    _clock?.cancel(); _next?.cancel();
    int stars;
    if (streakMode) {
      final won = streak >= cfg.streakTarget;
      stars = !won ? 0 : cfg.lives > 0 ? lives.clamp(1, 3) : 3;
    } else {
      // Unanswered questions (time up / out of lives) count as wrong.
      stars = AppData.quizStars(correct, cfg.count);
    }
    setState(() { complete = true; endReason = reason; earnedStars = stars; confetti = stars >= 2; });
    final store = context.read<AppStore>();
    store.addPoints(points);
    final aId = _activityId, lvl = _level;
    if (stars > 0) {
      if (aId != null && lvl != null) {
        store.completeActivityLevel(aId, lvl, stars: stars);
      } else {
        store.addStars(stars);
      }
    }
  }

  LevelDef? get _nextLevel {
    final aId = _activityId, lvl = _level;
    if (aId == null || lvl == null) return null;
    for (final a in AppData.readingActivities) {
      if (a.id == aId && lvl < a.levels.length) return a.levels[lvl];
    }
    return null;
  }

  void _playNext() {
    final n = _nextLevel;
    if (n == null) return;
    setState(() {
      params = {'levelId': n.id, 'levelName': n.name, 'levelNumber': n.level, 'activityId': _activityId, ...n.params};
      _start();
    });
  }

  // ─────────────────────────────── UI ───────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (complete) {
      return ScreenScaffold(child: Stack(children: [
        _result(),
        Positioned.fill(child: IgnorePointer(child: Confetti(visible: confetti, onComplete: () => setState(() => confetti = false)))),
      ]));
    }
    final answered = selected != null;
    return ScreenScaffold(child: Column(children: [
      _topBar(),
      _statusRow(),
      Expanded(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.md),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Column(children: [
          KeyedSubtree(key: ValueKey('q${answers.length}-${q.answer.id}'), child: PopIn(duration: const Duration(milliseconds: 380), child: _questionCard())),
          const SizedBox(height: Sp.md),
          KeyedSubtree(key: ValueKey('o${answers.length}-${q.answer.id}'), child: _optionsGrid()),
        ]))),
      )),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (c, a) => SizeTransition(sizeFactor: a, axisAlignment: -1, child: c),
        child: answered ? _feedbackPanel() : const SizedBox(width: double.infinity),
      ),
    ]));
  }

  Widget _topBar() {
    final total = streakMode ? cfg.streakTarget : cfg.count;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.xs),
      child: Row(children: [
        Pressable(onTap: () => Navigator.of(context).maybePop(), child: Container(width: 40, height: 40,
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border), boxShadow: toyShadow(AppColors.toyShadowColor, 2)),
            child: Icon(Icons.close_rounded, size: 22, color: AppColors.textPrimary))),
        const SizedBox(width: Sp.sm),
        // One segment per question, coloured as it is answered.
        Expanded(child: streakMode
            ? _bar(streak / total, AppColors.starGold)
            : Row(children: [
                for (int i = 0; i < total; i++) Expanded(child: Container(
                  height: 10, margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9999),
                    color: i < answers.length
                        ? (answers[i] ? AppColors.success : AppColors.error)
                        : i == answers.length ? AppColors.primary.withOpacity(0.45) : AppColors.border,
                  ),
                )),
              ])),
        const SizedBox(width: Sp.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(gradient: toneGradient(AppColors.starGold), borderRadius: BorderRadius.circular(9999),
              boxShadow: toyShadow(shade(AppColors.starGold), 2)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.bolt_rounded, size: 16, color: Color(0xFF6B4E00)),
            Text('$points', style: Fonts.body(13, w: FontWeight.w900, color: const Color(0xFF6B4E00))),
          ]),
        ),
      ]),
    );
  }

  Widget _bar(double v, Color c) => ClipRRect(
        borderRadius: BorderRadius.circular(9999),
        child: Stack(children: [
          Container(height: 10, color: AppColors.border),
          FractionallySizedBox(widthFactor: v.clamp(0.0, 1.0), child: Container(height: 10, color: c)),
        ]),
      );

  Widget _chip(IconData icon, String text, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: c.withOpacity(0.13), borderRadius: BorderRadius.circular(9999),
            border: Border.all(color: c.withOpacity(0.35))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: c), const SizedBox(width: 4),
          Text(text, style: Fonts.body(12.5, w: FontWeight.w800, color: AppColors.textPrimary)),
        ]),
      );

  Widget _statusRow() {
    final name = params['levelName'] as String?;
    final lvl = _level;
    final low = timed && timeLeft <= 10;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.xs),
      child: Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
        if (name != null) _chip(Icons.flag_rounded, lvl != null ? '${t('matchingQuiz.level', {'value': lvl})} · $name' : name, AppColors.primary),
        if (!streakMode) _chip(Icons.help_outline_rounded,
            t('matchingQuiz.questionOf', {'value': min(answers.length + (selected == null ? 1 : 0), cfg.count), 'total': cfg.count}), AppColors.primary),
        if (streakMode) _chip(Icons.local_fire_department_rounded,
            t('matchingQuiz.streakGoal', {'streak': streak, 'target': cfg.streakTarget}), AppColors.starGold),
        if (timed) _chip(Icons.timer_rounded, '${timeLeft}s', low ? AppColors.error : AppColors.success),
        if (cfg.lives > 0) Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: AppColors.error.withOpacity(0.10), borderRadius: BorderRadius.circular(9999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (int i = 0; i < cfg.lives; i++) Icon(i < lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 17, color: AppColors.error),
          ]),
        ),
        if (!streakMode && streak >= 3) _chip(Icons.local_fire_department_rounded,
            t('matchingQuiz.combo', {'n': streak}), AppColors.starGold),
      ]),
    );
  }

  String get _prompt => switch (q.mode) {
        _Mode.see => t('matchingQuiz.modeSee'),
        _Mode.listen => t('matchingQuiz.modeListen'),
        _Mode.reverse => t('matchingQuiz.modeReverse'),
        _Mode.picture => t('matchingQuiz.modePicture'),
      };

  Widget _questionCard() {
    final ex = exampleFor(q.answer.id);
    // Picture-style questions take the example word's scene colour.
    final themed = q.mode == _Mode.see || q.mode == _Mode.picture;
    final c = themed ? ex.color : AppColors.primary;
    Widget body;
    switch (q.mode) {
      case _Mode.see:
        body = Column(children: [
          Text(q.answer.character, style: Fonts.hindi(96, color: AppColors.textPrimary, height: 1.25)),
          if (cfg.pictureHint) Padding(padding: const EdgeInsets.only(top: Sp.sm),
              child: ExampleWordCard(letter: q.answer, label: t('matchingQuiz.hint'), compact: true)),
        ]);
      case _Mode.listen:
        body = Padding(padding: const EdgeInsets.symmetric(vertical: Sp.md), child: Pressable(
          onTap: () => speakLetterClear(q.answer.character, slow: slow),
          child: Container(width: 112, height: 112,
              decoration: BoxDecoration(gradient: toneGradient(AppColors.primary), shape: BoxShape.circle,
                  boxShadow: toyShadow(AppColors.primaryDark, 6)),
              child: Icon(Icons.volume_up_rounded, size: 54, color: AppColors.textOnPrimary)),
        ));
      case _Mode.reverse:
        body = Padding(padding: const EdgeInsets.symmetric(vertical: Sp.md), child: Column(children: [
          Text(q.answer.romanized, style: Fonts.display(52, color: AppColors.textPrimary)),
          Text('"${q.answer.pronunciation}"', style: Fonts.body(16, w: FontWeight.w700, color: AppColors.textSecondary)),
        ]));
      case _Mode.picture:
        body = Column(children: [
          Container(width: 120, height: 120, alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: c.withOpacity(0.5), width: 2),
                  boxShadow: [BoxShadow(color: c.withOpacity(0.3), blurRadius: 16, offset: const Offset(0, 6))]),
              child: Text(ex.emoji, style: const TextStyle(fontSize: 64))),
          const SizedBox(height: Sp.sm),
          Text(q.answer.exampleMeaning, style: Fonts.display(22, color: AppColors.textPrimary)),
        ]);
    }
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rad.xl2),
        color: AppColors.surface,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
          Color.alphaBlend(c.withOpacity(0.20), AppColors.surface),
          Color.alphaBlend(c.withOpacity(0.05), AppColors.surface),
        ]),
        border: Border.all(color: c.withOpacity(0.40), width: 1.5),
        boxShadow: softShadow(c),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        if (themed) Positioned(right: -16, top: -10, child: Opacity(opacity: 0.12,
            child: Text(ex.emoji, style: const TextStyle(fontSize: 120)))),
        Padding(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.md),
          child: Column(children: [
            Text(_prompt.toUpperCase(), textAlign: TextAlign.center,
                style: Fonts.body(12, w: FontWeight.w900, color: shade(c, 0.15)).copyWith(letterSpacing: 0.9)),
            const SizedBox(height: Sp.xs),
            body,
            if (q.mode == _Mode.listen || q.mode == _Mode.see) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              HearButton(onTap: () => speakLetterClear(q.answer.character, slow: slow),
                  label: q.mode == _Mode.listen ? t('matchingQuiz.hearAgain') : null, icon: Icons.volume_up_rounded),
              const SizedBox(width: Sp.sm),
              HearButton(
                onTap: () { final s = !slow; setState(() => slow = s); speakLetterClear(q.answer.character, slow: s); },
                label: slow ? t('matchingQuiz.slowOn') : t('matchingQuiz.slow'), icon: Icons.slow_motion_video_rounded),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _optionsGrid() {
    final opts = q.options;
    return LayoutBuilder(builder: (_, c) {
      final cols = opts.length <= 3 ? 1 : 2;
      final w = (c.maxWidth - Sp.sm * (cols - 1)) / cols;
      return Wrap(spacing: Sp.sm, runSpacing: Sp.sm, children: [
        for (int i = 0; i < opts.length; i++) SizedBox(width: w, child: _option(opts[i], i)),
      ]);
    });
  }

  Widget _option(HindiLetter opt, int i) {
    final answered = selected != null;
    final isAns = opt.id == q.answer.id, isSel = opt.id == selected;
    var bg = AppColors.surface, border = AppColors.border, fg = AppColors.textPrimary, edge = AppColors.toyShadowColor;
    var keyBg = AppColors.primary.withOpacity(0.12), keyFg = AppColors.primaryDark;
    IconData? mark;
    if (answered) {
      if (isAns) {
        bg = Color.alphaBlend(AppColors.success.withOpacity(0.16), AppColors.surface); border = AppColors.success;
        edge = AppColors.successDark; keyBg = AppColors.success; keyFg = Colors.white; mark = Icons.check_circle_rounded;
      } else if (isSel) {
        bg = Color.alphaBlend(AppColors.error.withOpacity(0.14), AppColors.surface); border = AppColors.error;
        edge = shade(AppColors.error); keyBg = AppColors.error; keyFg = Colors.white; mark = Icons.cancel_rounded;
      } else {
        fg = AppColors.textSecondary;
      }
    }
    final showsLetter = q.mode != _Mode.see;
    final content = showsLetter
        ? Text(opt.character, style: Fonts.hindi(40, color: fg, height: 1.25))
        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(opt.romanized, style: Fonts.display(22, color: fg, height: 1.1)),
            Text(opt.pronunciation, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Fonts.body(12, w: FontWeight.w600, color: AppColors.textSecondary)),
          ]);
    return Opacity(
      opacity: answered && !isAns && !isSel ? 0.55 : 1,
      child: Pressable(
        onTap: answered ? null : () => _select(opt),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: Sp.sm + 4, vertical: Sp.sm),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Rad.lg),
              border: Border.all(color: border, width: 2), boxShadow: toyShadow(edge, 4)),
          child: Row(children: [
            Container(width: 30, height: 30, alignment: Alignment.center,
                decoration: BoxDecoration(color: keyBg, borderRadius: BorderRadius.circular(9)),
                child: Text(String.fromCharCode(65 + i), style: Fonts.body(14, w: FontWeight.w900, color: keyFg))),
            const SizedBox(width: Sp.sm + 2),
            Expanded(child: content),
            if (mark != null) Icon(mark, size: 24, color: isAns ? AppColors.success : AppColors.error),
          ]),
        ),
      ),
    );
  }

  Widget _feedbackPanel() {
    final ok = answers.isNotEmpty && answers.last;
    final c = ok ? AppColors.success : AppColors.error;
    final a = q.answer;
    return Container(
      key: ValueKey('fb${answers.length}'),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.md + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.withOpacity(0.12), AppColors.surface),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Rad.xl)),
        border: Border(top: BorderSide(color: c, width: 2)),
      ),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 28, color: c),
            const SizedBox(width: Sp.sm),
            Expanded(child: Text(ok ? t('matchingQuiz.correctTitle') : t('matchingQuiz.wrongTitle'),
                style: Fonts.display(20, color: shade(c, 0.1)))),
            Text('${a.character}  =  ${a.romanized}', style: Fonts.body(16, w: FontWeight.w900, color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: Sp.sm),
          ExampleWordCard(letter: a, compact: true,
              onListen: () => speakLetterWithGuide(a.character, a.pronunciation, a.exampleWord)),
          if (!timed) ...[
            const SizedBox(height: Sp.sm),
            Pressable(
              onTap: _advance,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Sp.sm + 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: toneGradient(c), borderRadius: BorderRadius.circular(Rad.lg),
                    boxShadow: toyShadow(shade(c), 4)),
                child: Text(t('matchingQuiz.continue'), style: Fonts.body(17, w: FontWeight.w900, color: Colors.white)),
              ),
            ),
          ],
        ],
      ))),
    );
  }

  Widget _result() {
    final total = streakMode ? answers.length : cfg.count;
    final pct = total == 0 ? 0 : (correct * 100 / total).round();
    final passed = earnedStars > 0;
    final next = passed ? _nextLevel : null;
    final title = endReason == 'time' ? t('matchingQuiz.timeUp')
        : endReason == 'lives' ? t('matchingQuiz.outOfLives')
        : passed ? t('matchingQuiz.levelComplete') : t('matchingQuiz.keepPracticing');
    final emoji = earnedStars == 3 ? '🏆' : earnedStars == 2 ? '🎉' : earnedStars == 1 ? '👍' : endReason == 'time' ? '⏰' : '💪';
    Widget stat(String v, String l, IconData i, Color c) => Container(
          padding: const EdgeInsets.symmetric(vertical: Sp.sm + 2),
          decoration: BoxDecoration(color: c.withOpacity(0.10), borderRadius: BorderRadius.circular(Rad.md),
              border: Border.all(color: c.withOpacity(0.3))),
          child: Column(children: [
            Icon(i, size: 20, color: c),
            Text(v, style: Fonts.display(20)),
            Text(l, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Fonts.body(11.5, w: FontWeight.w700, color: AppColors.textSecondary)),
          ]),
        );
    Widget rule(int s, String need) => Expanded(child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: earnedStars == s ? AppColors.starGold.withOpacity(0.22) : Colors.transparent,
            borderRadius: BorderRadius.circular(Rad.sm),
            border: Border.all(color: earnedStars == s ? AppColors.starGold : AppColors.border)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int k = 0; k < s; k++) const Icon(Icons.star_rounded, size: 14, color: AppColors.starGold),
            ]),
            Text(need, style: Fonts.body(11.5, w: FontWeight.w800, color: AppColors.textSecondary)),
          ]),
        ));
    return Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(Sp.lg),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: PopIn(child: Container(
        padding: const EdgeInsets.fromLTRB(Sp.lg, Sp.lg, Sp.lg, Sp.lg),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(Rad.xl2),
            border: Border.all(color: AppColors.border), boxShadow: softShadow(AppColors.primary)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 60)),
          Text(title, textAlign: TextAlign.center, style: Fonts.display(26)),
          if (params['levelName'] is String)
            Text('${_level != null ? '${t('matchingQuiz.level', {'value': _level})} · ' : ''}${params['levelName']}',
                style: Fonts.body(13, w: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(height: Sp.md),
          StarRating(stars: earnedStars, size: 50),
          if (passed && earnedStars > previousBest && previousBest > 0) Padding(
            padding: const EdgeInsets.only(top: Sp.xs),
            child: _chip(Icons.trending_up_rounded, t('matchingQuiz.newBest'), AppColors.success)),
          const SizedBox(height: Sp.md),
          Row(children: [
            Expanded(child: stat('$correct/$total', t('matchingQuiz.correctLabel'), Icons.check_circle_rounded, AppColors.success)),
            const SizedBox(width: Sp.sm),
            Expanded(child: stat('$pct%', t('matchingQuiz.accuracy'), Icons.track_changes_rounded, AppColors.primary)),
            const SizedBox(width: Sp.sm),
            Expanded(child: stat('$bestStreak', t('matchingQuiz.bestStreak'), Icons.local_fire_department_rounded, AppColors.starGold)),
            const SizedBox(width: Sp.sm),
            Expanded(child: stat('+$points', t('matchingQuiz.points'), Icons.bolt_rounded, const Color(0xFFE0A526))),
          ]),
          const SizedBox(height: Sp.md),
          // How stars are earned, with this result highlighted.
          if (streakMode)
            Text(t('matchingQuiz.streakStarRule', {'target': cfg.streakTarget}), textAlign: TextAlign.center,
                style: Fonts.body(12.5, w: FontWeight.w700, color: AppColors.textSecondary))
          else
            Row(children: [
              rule(1, '50%+'), const SizedBox(width: 6), rule(2, '70%+'), const SizedBox(width: 6), rule(3, '90%+'),
            ]),
          const SizedBox(height: Sp.lg),
          Row(children: [
            Expanded(child: Pressable(
              onTap: () => setState(_start),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Sp.sm + 4),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(Rad.lg), color: AppColors.surface,
                    border: Border.all(color: AppColors.primary, width: 2)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.refresh_rounded, size: 18, color: AppColors.primary), const SizedBox(width: 6),
                  Flexible(child: Text(t('common.tryAgain'), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Fonts.body(15, w: FontWeight.w800, color: AppColors.primary))),
                ]),
              ),
            )),
            const SizedBox(width: Sp.sm),
            Expanded(child: Pressable(
              onTap: next != null ? _playNext : () => Navigator.of(context).maybePop(),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: Sp.sm + 4),
                decoration: BoxDecoration(gradient: toneGradient(next != null ? AppColors.success : AppColors.primary),
                    borderRadius: BorderRadius.circular(Rad.lg),
                    boxShadow: toyShadow(next != null ? AppColors.successDark : AppColors.primaryDark, 4)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Text(next != null ? t('matchingQuiz.nextLevel') : t('common.done2'), maxLines: 1,
                      overflow: TextOverflow.ellipsis, style: Fonts.body(15, w: FontWeight.w900, color: Colors.white))),
                  if (next != null) ...[const SizedBox(width: 4), const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white)],
                ]),
              ),
            )),
          ]),
        ]),
      ))),
    ));
  }
}
