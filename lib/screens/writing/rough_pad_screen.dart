import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/word_bank.dart';
import '../../services/speech_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/common.dart';
import '../../widgets/draw_canvas.dart';
import '../../widgets/stroke_guide.dart';
import '../../l10n.dart';

/// Scratch pad: a free-practice writing pad — nothing is graded or recorded.
///
/// * A tall page (copybook rows by default) that zooms 50–400 % and pans:
///   pinch / two fingers on touch, Ctrl + wheel and wheel with a mouse, or
///   the zoom buttons. Once a stylus is used, a single finger moves the page
///   so a resting palm never draws.
/// * Tools: pen, highlighter, eraser (the stylus's eraser end works too),
///   lasso select (then move, recolour, resize, duplicate or delete) and a
///   hand to move the page. Undo / redo for every change.
/// * The model word's stroke-order guide sits in an empty spot. When the
///   child writes over it, it moves to the next free spot after a short
///   pause, so each try gets a fresh guide.
class RoughPadScreen extends StatefulWidget {
  final Map<String, dynamic> params;
  const RoughPadScreen({super.key, this.params = const {}});
  @override
  State<RoughPadScreen> createState() => _RoughPadScreenState();
}

enum _Tool { pen, marker, eraser, select, hand }
enum _Paper { copybook, lines, grid, dots, plain }
enum _Mode { idle, draw, pan, pinch, locked }

const _inks = [
  Color(0xFF1F2933), Color(0xFF1565C0), Color(0xFFC62828), Color(0xFF2E7D32), Color(0xFFF59E2D),
  Color(0xFF6A1B9A), Color(0xFFD81B60), Color(0xFF00838F), Color(0xFF6D4C41), Color(0xFFFFFFFF),
];
const _sizes = [2.5, 4.5, 7.0, 11.0];
const _papers = [
  (Color(0xFFFFFFFF), 'roughPad.white', false), (Color(0xFFFFF8E7), 'roughPad.cream', false),
  (Color(0xFFEFF6FF), 'roughPad.sky', false), (Color(0xFF233A31), 'roughPad.board', true),
];

class _RoughPadScreenState extends State<RoughPadScreen> {
  static const _rowH = 120.0, _rows = 24, _margin = 14.0, _minScale = 0.5, _maxScale = 4.0;

  late final List<PracticeWord> words;
  int sel = 0;
  bool guide = true;

  // Ink and history.
  List<_Ink> ink = [];
  final _undo = <List<_Ink>>[], _redo = <List<_Ink>>[];
  List<Offset>? _live; // stroke or lasso being drawn, in page coordinates
  Set<int> selected = {};
  Offset? _eraserAt;

  // Tool and style.
  _Tool tool = _Tool.pen;
  Color pen = _inks[1];
  double size = _sizes[1];
  _Paper paper = _Paper.copybook;
  int paperColor = 0;

  // View: screen = origin + page * scale.
  double scale = 1, pageW = 0;
  Offset origin = Offset.zero;
  Size vp = Size.zero;

  // Guide spot on the page.
  int gRow = 0;
  double gX = _margin;
  Timer? _guideTimer;

  // Pointers.
  final _pts = <int, Offset>{};
  _Mode _mode = _Mode.idle;
  int? _activeId;
  _Tool _act = _Tool.pen;
  bool _stylusSeen = false, _moving = false, _erased = false;
  Offset _last = Offset.zero, _pinchFocus = Offset.zero;
  double _pinchDist = 1, _pinchScale = 1;

  @override
  void initState() {
    super.initState();
    // Words from the calling screen first, then the rest of the bank.
    final first = ((widget.params['words'] as List?) ?? const []).cast<String>();
    words = [
      for (final w in first) ...practiceWords.where((p) => p.word == w),
      ...practiceWords.where((p) => !first.contains(p.word)),
    ];
  }

  @override
  void dispose() { _guideTimer?.cancel(); super.dispose(); }

  PracticeWord get word => words[sel];
  double get pageH => _rows * _rowH;
  bool get darkPaper => _papers[paperColor].$3;

  // ---------------------------------------------------------------- view

  Offset toPage(Offset screen) => (screen - origin) / scale;

  void _clampView() {
    double axis(double o, double content, double view) =>
        content <= view ? (view - content) / 2 : o.clamp(view - content, 0.0);
    origin = Offset(axis(origin.dx, pageW * scale, vp.width), axis(origin.dy, pageH * scale, vp.height));
  }

  void _zoomAt(double s, Offset focal) {
    final p = toPage(focal);
    setState(() {
      scale = s.clamp(_minScale, _maxScale);
      origin = focal - p * scale;
      _clampView();
    });
  }

  void _zoomBy(double f) => _zoomAt(scale * f, vp.center(Offset.zero));
  void _fit() => setState(() { scale = 1; origin = Offset(0, origin.dy); _clampView(); });

  // -------------------------------------------------------------- pointers

  void _down(PointerDownEvent e) {
    _guideTimer?.cancel();
    final stylus = e.kind == PointerDeviceKind.stylus || e.kind == PointerDeviceKind.invertedStylus;
    if (stylus) _stylusSeen = true;
    _pts[e.pointer] = e.localPosition;
    if (_pts.length >= 2) {
      if (_mode == _Mode.draw) _cancelAction();
      final p = _pts.values.take(2).toList();
      _pinchDist = math.max((p[0] - p[1]).distance, 1);
      _pinchScale = scale;
      _pinchFocus = toPage((p[0] + p[1]) / 2);
      _mode = _Mode.pinch;
      return;
    }
    if (_mode != _Mode.idle) return;
    _activeId = e.pointer;
    final panOnly = tool == _Tool.hand || e.buttons == kMiddleMouseButton ||
        (_stylusSeen && e.kind == PointerDeviceKind.touch);
    if (panOnly) { _mode = _Mode.pan; return; }
    _mode = _Mode.draw;
    _begin(toPage(e.localPosition), e.kind == PointerDeviceKind.invertedStylus ? _Tool.eraser : tool);
  }

  void _move(PointerMoveEvent e) {
    final prev = _pts[e.pointer];
    if (prev == null) return;
    _pts[e.pointer] = e.localPosition;
    switch (_mode) {
      case _Mode.pinch:
        final p = _pts.values.take(2).toList();
        setState(() {
          scale = (_pinchScale * (p[0] - p[1]).distance / _pinchDist).clamp(_minScale, _maxScale);
          origin = (p[0] + p[1]) / 2 - _pinchFocus * scale;
          _clampView();
        });
      case _Mode.pan when e.pointer == _activeId:
        setState(() { origin += e.localPosition - prev; _clampView(); });
      case _Mode.draw when e.pointer == _activeId:
        _continue(toPage(e.localPosition));
      default:
    }
  }

  void _up(PointerEvent e) {
    _pts.remove(e.pointer);
    if (_mode == _Mode.draw && e.pointer == _activeId) _finish();
    // After a pinch the last finger must lift before it can draw again.
    if (_mode == _Mode.pinch && _pts.length < 2) _mode = _Mode.locked;
    if (_pts.isEmpty) { _mode = _Mode.idle; _activeId = null; }
  }

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) {
      _zoomAt(scale * math.pow(1.0015, -e.scrollDelta.dy), e.localPosition);
    } else {
      setState(() { origin -= e.scrollDelta; _clampView(); });
    }
  }

  // ----------------------------------------------------------------- tools

  void _snapshot() {
    _undo.add(List.of(ink));
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
  }

  void _begin(Offset p, _Tool t) {
    _act = t; _last = p;
    setState(() {
      switch (t) {
        case _Tool.pen || _Tool.marker:
          selected = {};
          _live = [p];
        case _Tool.eraser:
          _erased = false;
          _eraseAt(p);
        case _Tool.select:
          final box = _selectionBounds;
          _moving = box != null && box.inflate(16 / scale).contains(p);
          if (_moving) {
            _snapshot();
          } else {
            selected = {};
            _live = [p];
          }
        case _Tool.hand:
      }
    });
  }

  void _continue(Offset p) {
    setState(() {
      switch (_act) {
        case _Tool.pen || _Tool.marker:
          if ((p - _live!.last).distance * scale > 0.8) _live!.add(p);
        case _Tool.eraser:
          _eraseAt(p);
        case _Tool.select:
          if (_moving) {
            final d = p - _last;
            ink = [for (int i = 0; i < ink.length; i++) selected.contains(i) ? ink[i].shifted(d) : ink[i]];
          } else {
            _live!.add(p);
          }
        case _Tool.hand:
      }
      _last = p;
    });
  }

  void _finish() {
    setState(() {
      switch (_act) {
        case _Tool.pen || _Tool.marker:
          _snapshot();
          final m = _act == _Tool.marker;
          ink = [...ink, _Ink(_live!, pen, m ? size * 3.2 : size, marker: m)];
          _scheduleGuideCheck();
        case _Tool.eraser:
          _eraserAt = null;
        case _Tool.select:
          if (!_moving) _selectInLasso(_live!);
          _moving = false;
        case _Tool.hand:
      }
      _live = null;
    });
  }

  void _cancelAction() => setState(() { _live = null; _eraserAt = null; _moving = false; });

  void _eraseAt(Offset p) {
    final r = 10 / scale;
    _eraserAt = p;
    final hit = {for (int i = 0; i < ink.length; i++) if (ink[i].touches(p, r)) i};
    if (hit.isEmpty) return;
    if (!_erased) { _snapshot(); _erased = true; }
    ink = [for (int i = 0; i < ink.length; i++) if (!hit.contains(i)) ink[i]];
    selected = {};
  }

  void _selectInLasso(List<Offset> lasso) {
    final box = _boundsOf(lasso);
    if (box.longestSide * scale < 10) {
      // A tap picks the top stroke under the finger.
      for (int i = ink.length - 1; i >= 0; i--) {
        if (ink[i].touches(lasso.first, 10 / scale)) { selected = {i}; return; }
      }
      selected = {};
      return;
    }
    selected = {
      for (int i = 0; i < ink.length; i++)
        if (ink[i].pts.where((q) => _inPolygon(q, lasso)).length >= ink[i].pts.length * 0.6) i,
    };
  }

  Rect? get _selectionBounds => selected.isEmpty
      ? null
      : selected.map((i) => ink[i].bounds).reduce((a, b) => a.expandToInclude(b));

  void _undoStep() {
    if (_undo.isEmpty) return;
    setState(() { _redo.add(ink); ink = _undo.removeLast(); selected = {}; });
  }

  void _redoStep() {
    if (_redo.isEmpty) return;
    setState(() { _undo.add(ink); ink = _redo.removeLast(); selected = {}; });
  }

  void _clearPage() {
    if (ink.isEmpty) return;
    setState(() { _snapshot(); ink = []; selected = {}; _placeGuide(fresh: true); });
  }

  void _deleteSelection() {
    if (selected.isEmpty) return;
    setState(() {
      _snapshot();
      ink = [for (int i = 0; i < ink.length; i++) if (!selected.contains(i)) ink[i]];
      selected = {};
    });
  }

  void _duplicateSelection() {
    if (selected.isEmpty) return;
    setState(() {
      _snapshot();
      final copies = [for (final i in selected.toList()..sort()) ink[i].shifted(const Offset(24, 24))];
      final n = ink.length;
      ink = [...ink, ...copies];
      selected = {for (int k = 0; k < copies.length; k++) n + k};
    });
  }

  void _pickColor(Color c) => setState(() {
        pen = c;
        if (tool == _Tool.eraser || tool == _Tool.hand) tool = _Tool.pen;
        if (selected.isNotEmpty) {
          _snapshot();
          ink = [for (int i = 0; i < ink.length; i++) selected.contains(i) ? ink[i].restyled(color: c) : ink[i]];
        }
      });

  void _pickSize(double s) => setState(() {
        size = s;
        if (selected.isNotEmpty) {
          _snapshot();
          ink = [
            for (int i = 0; i < ink.length; i++)
              selected.contains(i) ? ink[i].restyled(width: ink[i].marker ? s * 3.2 : s) : ink[i],
          ];
        }
      });

  void _pickTool(_Tool t) => setState(() { tool = t; if (t != _Tool.select) selected = {}; });

  void _setPaperColor(int i) => setState(() {
        final wasDark = darkPaper;
        paperColor = i;
        // Keep the pen readable when switching between light paper and the board.
        if (darkPaper && !wasDark && pen.computeLuminance() < 0.2) pen = _inks.last;
        if (!darkPaper && wasDark && pen.computeLuminance() > 0.8) pen = _inks.first;
      });

  // ----------------------------------------------------------------- guide

  double get _guideScale => math.min(1.0, (pageW - 2 * _margin) / (word.units.length * 0.9 * _rowH));
  Size get _guideSize => Size(word.units.length * 0.9 * _rowH * _guideScale, _rowH * _guideScale);
  Rect _guideRectAt(int row, double x) =>
      Rect.fromLTWH(x, row * _rowH + (_rowH - _guideSize.height) / 2, _guideSize.width, _guideSize.height);

  bool get _guideBlocked {
    final g = _guideRectAt(gRow, gX).deflate(4);
    return ink.any((s) => s.bounds.overlaps(g));
  }

  /// Leftmost x in [row] where the guide fits without touching ink.
  double? _fitInRow(int row) {
    final top = row * _rowH, bottom = top + _rowH, w = _guideSize.width;
    final spans = [
      for (final s in ink)
        if (s.bounds.bottom > top + _rowH * 0.15 && s.bounds.top < bottom - _rowH * 0.15)
          (s.bounds.left - 12, s.bounds.right + 12),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    var x = _margin;
    for (final (l, r) in spans) {
      if (x + w <= l) break;
      x = math.max(x, r);
    }
    return x + w <= pageW - _margin ? x : null;
  }

  /// Moves the guide to the nearest free spot: rows on screen first, from
  /// its own row downwards. [fresh] starts again from the top of the screen.
  void _placeGuide({bool fresh = false}) {
    if (pageW == 0 || (!fresh && !_guideBlocked)) return;
    final firstVisible = (-origin.dy / scale / _rowH).ceil().clamp(0, _rows - 1);
    final lastVisible = ((vp.height - origin.dy) / scale / _rowH).floor().clamp(1, _rows) - 1;
    final start = fresh ? firstVisible : gRow;
    final order = [for (int i = 0; i < _rows; i++) (start + i) % _rows];
    bool visible(int r) => r >= firstVisible && r <= lastVisible;
    for (final r in [...order.where(visible), ...order.where((r) => !visible(r))]) {
      final x = _fitInRow(r);
      if (x == null) continue;
      gRow = r; gX = x;
      if (!visible(r)) {
        // Every row on screen is full: bring the new spot into view.
        origin = Offset(origin.dx, -(r * _rowH - _rowH * 0.5) * scale);
        _clampView();
      }
      return;
    }
  }

  /// Waits for a pause after writing, so the guide never jumps mid-word.
  void _scheduleGuideCheck() {
    _guideTimer?.cancel();
    if (!guide) return;
    _guideTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted && _mode == _Mode.idle && _guideBlocked) setState(() => _placeGuide());
    });
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undoStep,
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): _redoStep,
            const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redoStep,
            const SingleActivator(LogicalKeyboardKey.delete): _deleteSelection,
            const SingleActivator(LogicalKeyboardKey.backspace): _deleteSelection,
            const SingleActivator(LogicalKeyboardKey.equal, control: true): () => _zoomBy(1.25),
            const SingleActivator(LogicalKeyboardKey.minus, control: true): () => _zoomBy(0.8),
            const SingleActivator(LogicalKeyboardKey.digit0, control: true): _fit,
          },
          child: Focus(autofocus: true, child: SafeArea(bottom: false, child: Column(children: [
            HeaderBar(title: t('roughPad.roughPage'), subtitle: t('roughPad.freePractice'),
                onBack: () => Navigator.of(context).maybePop()),
            _wordStrip(),
            _modelRow(),
            _toolbar(),
            const SizedBox(height: Sp.sm),
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.md), child: _pad())),
            _styleBar(),
          ]))),
        ),
      );

  Widget _wordStrip() => SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Sp.md),
          itemCount: words.length,
          separatorBuilder: (_, __) => const SizedBox(width: Sp.sm),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () {
              setState(() { sel = i; _placeGuide(fresh: true); });
              speakHindi(words[i].word, rate: 0.7);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Sp.md), alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i == sel ? AppColors.secondary : AppColors.surface,
                borderRadius: BorderRadius.circular(Rad.md),
                border: Border.all(color: i == sel ? AppColors.secondary : AppColors.border)),
              child: Text(words[i].word, style: Fonts.hindi(20, height: 1.3,
                  color: i == sel ? AppColors.textOnPrimary : AppColors.textPrimary)),
            ),
          ),
        ),
      );

  Widget _modelRow() => Padding(
        padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.sm),
        child: Row(children: [
          Text(word.word, style: Fonts.hindi(28, height: 1.2)),
          IconButton(
            tooltip: t('roughPad.listen'), visualDensity: VisualDensity.compact,
            icon: Icon(Icons.volume_up_rounded, color: AppColors.secondary),
            onPressed: () => speakHindi(word.word, rate: 0.7)),
          Expanded(child: Text(word.meaning, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Fonts.body(14, w: FontWeight.w700, color: AppColors.textSecondary))),
          _Pill(icon: Icons.route, label: t('roughPad.guide'), on: guide, onTap: () => setState(() {
            guide = !guide;
            if (guide) _placeGuide();
          })),
        ]),
      );

  Widget _toolbar() {
    Widget tb(_Tool t, Widget icon, String tip) => _ToolButton(tip: tip, active: tool == t, onTap: () => _pickTool(t), child: icon);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Sp.md),
      child: _Card(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        tb(_Tool.pen, const Icon(Icons.edit_rounded), t('roughPad.pen')),
        tb(_Tool.marker, const Icon(Icons.border_color), t('roughPad.marker')),
        tb(_Tool.eraser, const _EraserIcon(), t('roughPad.eraser')),
        tb(_Tool.select, const Icon(Icons.highlight_alt), t('roughPad.select')),
        tb(_Tool.hand, const Icon(Icons.pan_tool), t('roughPad.hand')),
        const _Divider(),
        _ToolButton(tip: t('common.undo'), onTap: _undo.isEmpty ? null : _undoStep, child: const Icon(Icons.undo)),
        _ToolButton(tip: t('roughPad.redo'), onTap: _redo.isEmpty ? null : _redoStep, child: const Icon(Icons.redo)),
        const _Divider(),
        _ToolButton(tip: t('roughPad.paper'), onTap: _paperSheet, child: const Icon(Icons.texture)),
        _ToolButton(tip: t('roughPad.clearPage'), onTap: ink.isEmpty ? null : _clearPage,
            color: AppColors.error, child: const Icon(Icons.delete_sweep_outlined)),
      ]))),
    );
  }

  Widget _styleBar() => Padding(
        padding: EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.sm + MediaQuery.paddingOf(context).bottom),
        child: _Card(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final s in _sizes) _ToolButton(
            tip: t('roughPad.penSize'), active: size == s, onTap: () => _pickSize(s),
            child: Container(width: s + 4, height: s + 4,
                decoration: BoxDecoration(color: AppColors.textPrimary, shape: BoxShape.circle))),
          const _Divider(),
          for (final c in _inks) GestureDetector(
            onTap: () => _pickColor(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 28, height: 28, margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(color: c, shape: BoxShape.circle,
                  border: Border.all(color: pen == c ? AppColors.secondary : AppColors.border, width: pen == c ? 3 : 1.5),
                  boxShadow: pen == c ? [BoxShadow(color: c.withOpacity(0.4), blurRadius: 6)] : null),
            ),
          ),
        ]))),
      );

  Widget _pad() => LayoutBuilder(builder: (_, c) {
        final box = c.biggest;
        if (pageW == 0) {
          pageW = box.width; vp = box; _clampView();
          WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() => _placeGuide(fresh: true)); });
        } else if (box != vp) {
          vp = box; _clampView();
        }
        final paperDef = _papers[paperColor];
        return ClipRRect(
          borderRadius: BorderRadius.circular(Rad.lg),
          child: Stack(children: [
            Positioned.fill(key: const ValueKey('rough-pad-surface'), child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new, (_) {})},
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down, onPointerMove: _move, onPointerUp: _up, onPointerCancel: _up,
                onPointerSignal: _wheel,
                child: Stack(children: [
                  Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _PaperPainter(
                      origin: origin, scale: scale, page: Size(pageW, pageH), rowH: _rowH, style: paper,
                      color: paperDef.$1, dark: paperDef.$3, desk: AppColors.border)))),
                  if (guide) _guideLayer(),
                  Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _InkPainter(
                      ink: ink, origin: origin, scale: scale, selected: selected,
                      live: _live == null ? null : (_live!, _act == _Tool.select ? null : (pen, _act == _Tool.marker ? size * 3.2 : size, _act == _Tool.marker)),
                      eraser: _eraserAt, selectColor: AppColors.secondary)))),
                ]),
              ),
            )),
            if (selected.isNotEmpty && !_moving) Positioned(top: Sp.sm, left: 0, right: 0, child: Center(child: _selectionBar())),
            Positioned(right: Sp.sm, bottom: Sp.sm, child: _zoomControls()),
          ]),
        );
      });

  Widget _guideLayer() {
    final target = _guideRectAt(gRow, gX);
    return Positioned.fill(child: IgnorePointer(child: TweenAnimationBuilder<Offset>(
      tween: Tween(end: target.topLeft),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
      builder: (_, at, __) {
        final cell = Size(0.9 * _rowH * _guideScale * scale, _rowH * _guideScale * scale);
        final screen = origin + at * scale;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: screen.dx, top: screen.dy, child: Opacity(opacity: 0.7, child: Row(children: [
            for (final u in word.units) SizedBox.fromSize(size: cell,
                child: StrokeOrderGuide(character: u, top: 0.25, bottom: 0.8)),
          ]))),
        ]);
      },
    )));
  }

  Widget _selectionBar() => _Card(child: Row(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
          child: Text(t('roughPad.selectionHint'), style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary))),
        _ToolButton(tip: t('roughPad.duplicate'), onTap: _duplicateSelection, child: const Icon(Icons.content_copy_rounded)),
        _ToolButton(tip: t('common.delete'), onTap: _deleteSelection, color: AppColors.error, child: const Icon(Icons.delete_outline)),
        _ToolButton(tip: t('common.done'), onTap: () => setState(() => selected = {}), child: const Icon(Icons.check_rounded)),
      ]));

  Widget _zoomControls() => _Card(child: Row(mainAxisSize: MainAxisSize.min, children: [
        _ToolButton(tip: t('roughPad.zoomOut'), onTap: scale <= _minScale ? null : () => _zoomBy(0.8), child: const Icon(Icons.zoom_out)),
        Tooltip(message: t('roughPad.fitPage'), child: InkWell(
          onTap: _fit, borderRadius: BorderRadius.circular(Rad.sm),
          child: SizedBox(width: 52, child: Text('${(scale * 100).round()}%', textAlign: TextAlign.center,
              style: Fonts.body(13, w: FontWeight.w800, color: AppColors.textPrimary))))),
        _ToolButton(tip: t('roughPad.zoomIn'), onTap: scale >= _maxScale ? null : () => _zoomBy(1.25), child: const Icon(Icons.zoom_in)),
      ]));

  void _paperSheet() => showModalBottomSheet(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Rad.lg))),
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
          Widget label(String s) => Padding(padding: const EdgeInsets.only(top: Sp.md, bottom: Sp.sm),
              child: Text(s, style: Fonts.body(13, w: FontWeight.w800, color: AppColors.textSecondary)));
          return SafeArea(child: Padding(
            padding: const EdgeInsets.fromLTRB(Sp.md, Sp.sm, Sp.md, Sp.md),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('roughPad.paper'), style: Fonts.display(20)),
              label(t('roughPad.paperStyle')),
              Wrap(spacing: Sp.sm, runSpacing: Sp.sm, children: [
                for (final (p, key) in [(_Paper.copybook, 'roughPad.copybook'), (_Paper.lines, 'roughPad.lines'),
                    (_Paper.grid, 'roughPad.grid'), (_Paper.dots, 'roughPad.dots'), (_Paper.plain, 'roughPad.plain')])
                  ChoiceChip(label: Text(t(key)), selected: paper == p,
                      onSelected: (_) { setState(() => paper = p); refresh(() {}); }),
              ]),
              label(t('roughPad.paperColour')),
              Wrap(spacing: Sp.md, runSpacing: Sp.sm, children: [
                for (int i = 0; i < _papers.length; i++) GestureDetector(
                  onTap: () { _setPaperColor(i); refresh(() {}); },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(color: _papers[i].$1,
                        borderRadius: BorderRadius.circular(Rad.sm),
                        border: Border.all(color: paperColor == i ? AppColors.secondary : AppColors.border,
                            width: paperColor == i ? 3 : 1.5))),
                    const SizedBox(height: 4),
                    Text(t(_papers[i].$2), style: Fonts.body(12, w: FontWeight.w700, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
            ]),
          ));
        }),
      );
}

// ------------------------------------------------------------------ model

class _Ink {
  final List<Offset> pts;
  final Color color;
  final double width;
  final bool marker;
  _Ink(this.pts, this.color, this.width, {this.marker = false});

  late final Rect bounds = _boundsOf(pts).inflate(width / 2);

  _Ink shifted(Offset d) => _Ink([for (final p in pts) p + d], color, width, marker: marker);
  _Ink restyled({Color? color, double? width}) => _Ink(pts, color ?? this.color, width ?? this.width, marker: marker);

  bool touches(Offset p, double r) {
    if (!bounds.inflate(r).contains(p)) return false;
    final reach = r + width / 2;
    if (pts.length == 1) return (pts.first - p).distance <= reach;
    for (int i = 0; i + 1 < pts.length; i++) {
      if (_segmentDistance(p, pts[i], pts[i + 1]) <= reach) return true;
    }
    return false;
  }
}

Rect _boundsOf(List<Offset> pts) {
  var l = pts.first.dx, t = pts.first.dy, r = l, b = t;
  for (final p in pts) {
    l = math.min(l, p.dx); r = math.max(r, p.dx); t = math.min(t, p.dy); b = math.max(b, p.dy);
  }
  return Rect.fromLTRB(l, t, r, b);
}

double _segmentDistance(Offset p, Offset a, Offset b) {
  final ab = b - a, len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  final k = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * k)).distance;
}

bool _inPolygon(Offset p, List<Offset> poly) {
  var inside = false;
  for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) && p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) inside = !inside;
  }
  return inside;
}

/// A smooth path through the points (quadratic curves between midpoints).
Path _smooth(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  if (pts.length < 3) {
    for (final p in pts.skip(1)) { path.lineTo(p.dx, p.dy); }
    return path;
  }
  for (int i = 1; i < pts.length - 1; i++) {
    final mid = (pts[i] + pts[i + 1]) / 2;
    path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
  }
  path.lineTo(pts.last.dx, pts.last.dy);
  return path;
}

// --------------------------------------------------------------- painters

class _PaperPainter extends CustomPainter {
  final Offset origin; final double scale, rowH; final Size page;
  final _Paper style; final Color color, desk; final bool dark;
  _PaperPainter({required this.origin, required this.scale, required this.page, required this.rowH,
      required this.style, required this.color, required this.dark, required this.desk});

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = desk.withOpacity(0.35));
    final rect = Rect.fromLTWH(origin.dx, origin.dy, page.width * scale, page.height * scale);
    c.drawRect(rect.shift(const Offset(0, 2)), Paint()..color = Colors.black26..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRect(rect, Paint()..color = color);

    c.save();
    c.clipRect(rect);
    c.translate(origin.dx, origin.dy);
    c.scale(scale);
    final top = math.max(0.0, -origin.dy / scale), bottom = math.min(page.height, (s.height - origin.dy) / scale);
    final line = Paint()..color = dark ? Colors.white24 : const Color(0xFFB8CBE0)..strokeWidth = 1;
    switch (style) {
      case _Paper.copybook:
        for (int r = (top / rowH).floor(); r * rowH < bottom; r++) {
          c.save();
          c.translate(0, r * rowH);
          WritingGuidePainter.paintGuides(c, Size(page.width, rowH), top: 0.25, bottom: 0.8, labels: false);
          c.restore();
        }
      case _Paper.lines:
        for (double y = (top / 40).floor() * 40 + 40; y < bottom; y += 40) { c.drawLine(Offset(0, y), Offset(page.width, y), line); }
        c.drawLine(const Offset(44, 0), Offset(44, page.height), Paint()..color = const Color(0xFFE57373)..strokeWidth = 1.5);
      case _Paper.grid:
        for (double y = (top / 30).floor() * 30; y < bottom; y += 30) { c.drawLine(Offset(0, y), Offset(page.width, y), line); }
        for (double x = 0; x < page.width; x += 30) { c.drawLine(Offset(x, top), Offset(x, bottom), line); }
      case _Paper.dots:
        final dot = Paint()..color = line.color;
        for (double y = (top / 30).floor() * 30 + 15; y < bottom; y += 30) {
          for (double x = 15; x < page.width; x += 30) { c.drawCircle(Offset(x, y), 1.6, dot); }
        }
      case _Paper.plain:
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _PaperPainter o) => o.origin != origin || o.scale != scale || o.page != page ||
      o.style != style || o.color != color || o.desk != desk;
}

class _InkPainter extends CustomPainter {
  final List<_Ink> ink; final Offset origin; final double scale; final Set<int> selected;
  /// Points being drawn, with (colour, width, marker) for a stroke or null for a lasso.
  final (List<Offset>, (Color, double, bool)?)? live;
  final Offset? eraser; final Color selectColor;
  _InkPainter({required this.ink, required this.origin, required this.scale, required this.selected,
      required this.live, required this.eraser, required this.selectColor});

  void _stroke(Canvas c, List<Offset> pts, Color color, double width, bool marker) {
    final col = marker ? color.withOpacity(0.35) : color;
    if (pts.length == 1) { c.drawCircle(pts.first, width / 2, Paint()..color = col); return; }
    c.drawPath(_smooth(pts), Paint()..color = col..strokeWidth = width..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.translate(origin.dx, origin.dy);
    c.scale(scale);
    final view = Rect.fromLTWH(-origin.dx / scale, -origin.dy / scale, s.width / scale, s.height / scale);
    for (final i in ink) {
      if (i.bounds.overlaps(view)) _stroke(c, i.pts, i.color, i.width, i.marker);
    }
    if (selected.isNotEmpty) {
      final box = selected.where((i) => i < ink.length).map((i) => ink[i].bounds)
          .reduce((a, b) => a.expandToInclude(b)).inflate(8 / scale);
      c.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(6 / scale)), Paint()..color = selectColor.withOpacity(0.08));
      c.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(6 / scale)),
          Paint()..color = selectColor..style = PaintingStyle.stroke..strokeWidth = 1.5 / scale);
    }
    if (live case (final pts, final style)) {
      if (style case (final color, final width, final marker)) {
        _stroke(c, pts, color, width, marker);
      } else if (pts.length > 1) {
        c.drawPath(Path()..addPolygon(pts, true), Paint()..color = selectColor.withOpacity(0.08));
        c.drawPath(Path()..addPolygon(pts, false), Paint()..color = selectColor..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / scale);
      }
    }
    if (eraser != null) {
      c.drawCircle(eraser!, 10 / scale, Paint()..color = Colors.grey.withOpacity(0.25));
      c.drawCircle(eraser!, 10 / scale, Paint()..color = Colors.grey..style = PaintingStyle.stroke..strokeWidth = 1 / scale);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _InkPainter o) => true;
}

// ---------------------------------------------------------------- widgets

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Rad.md),
          border: Border.all(color: AppColors.border),
          boxShadow: [BoxShadow(color: AppColors.toyShadowColor.withOpacity(0.12), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: child,
      );
}

class _ToolButton extends StatelessWidget {
  final String tip; final Widget child; final VoidCallback? onTap; final bool active; final Color? color;
  const _ToolButton({required this.tip, required this.child, this.onTap, this.active = false, this.color});
  @override
  Widget build(BuildContext context) {
    final fg = onTap == null ? AppColors.border : active ? AppColors.textOnPrimary : color ?? AppColors.textPrimary;
    return Tooltip(message: tip, child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: active ? AppColors.secondary : Colors.transparent,
        borderRadius: BorderRadius.circular(Rad.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rad.sm), onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Center(child: IconTheme(
              data: IconThemeData(color: fg, size: 22),
              child: DefaultTextStyle.merge(style: TextStyle(color: fg), child: child)))),
        ),
      ),
    ));
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Container(width: 1, height: 26, margin: const EdgeInsets.symmetric(horizontal: 6),
      color: AppColors.border);
}

class _Pill extends StatelessWidget {
  final IconData icon; final String label; final bool on; final VoidCallback onTap;
  const _Pill({required this.icon, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final fg = on ? AppColors.textOnPrimary : AppColors.textPrimary;
    return GestureDetector(onTap: onTap, child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: on ? AppColors.secondary : AppColors.surface,
          borderRadius: BorderRadius.circular(Rad.xl), border: Border.all(color: on ? AppColors.secondary : AppColors.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: fg), const SizedBox(width: 4),
        Text(label, style: Fonts.body(13, w: FontWeight.w800, color: fg)),
      ]),
    ));
  }
}

/// Material has no eraser icon: a tilted two-tone block, drawn in the icon colour.
class _EraserIcon extends StatelessWidget {
  const _EraserIcon();
  @override
  Widget build(BuildContext context) {
    final c = IconTheme.of(context).color ?? AppColors.textPrimary;
    return Transform.rotate(angle: -0.7, child: Container(
      width: 20, height: 11,
      decoration: BoxDecoration(border: Border.all(color: c, width: 2), borderRadius: BorderRadius.circular(3)),
      child: Row(children: [const Spacer(), Container(width: 6, color: c)]),
    ));
  }
}
