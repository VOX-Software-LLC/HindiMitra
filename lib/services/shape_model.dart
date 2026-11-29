import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;
import '../data/models.dart' show Pt;
import 'shape_model_runtime_stub.dart' if (dart.library.ffi) 'shape_model_runtime.dart' as runtime;

/// What the on-device letter-shape model thinks of one written letter,
/// every value 0-1. Trained by tool/shape_model on handwriting generated from
/// the app's own letter templates (see tool/shape_model/metrics.json).
class ShapeAssessment {
  /// Chance the drawing is the target letter at all.
  final double same;
  /// Each part's shape once size, slant and stretch are set aside.
  final double shape;
  /// Width/height kept (1) or squashed / stretched (0).
  final double proportion;
  /// Top on the header line and bottom on the base line.
  final double alignment;
  /// Share of the letter's path not drawn.
  final double missing;
  /// Ink that is not part of the letter.
  final double extra;
  /// Where parts are missing, [ShapeModel.heatRes]² values, row by row.
  final List<double> heat;
  const ShapeAssessment({required this.same, required this.shape, required this.proportion,
      required this.alignment, required this.missing, required this.extra, required this.heat});

  /// For each target stroke, how strongly the model marks it as missing
  /// (mean of the map along the stroke).
  List<double> strokeMissing(List<List<Pt>> target) {
    const n = ShapeModel.heatRes;
    return [
      for (final s in target)
        () {
          final pts = ShapeModel.densify(s);
          if (pts.isEmpty) return 0.0;
          double sum = 0;
          for (final p in pts) {
            final x = (p.x * n).floor().clamp(0, n - 1), y = (p.y * n).floor().clamp(0, n - 1);
            sum += heat[y * n + x];
          }
          return sum / pts.length;
        }(),
    ];
  }
}

/// Runs the letter-shape CNN (assets/models/letter_shape.tflite) on Android
/// and iOS. Elsewhere — the web, tests — it is simply unavailable and
/// [assess] returns null, so grading falls back to the stroke checks alone.
class ShapeModel {
  /// Must match tool/shape_model/gen.py.
  static const res = 64, heatRes = 16;
  static const step = 0.012, inkWidth = 2.2, targetWidth = 1.6;

  /// Scores the drawing [paths] (pad pixels, pad [canvasSize] square) against
  /// the [target] letter's 0..1 strokes; null when the model can't run.
  static Future<ShapeAssessment?> assess(List<List<Offset>> paths, double canvasSize, List<List<Pt>> target) async {
    if (paths.every((s) => s.isEmpty) || target.isEmpty || canvasSize <= 0) return null;
    final input = inputFor(paths, canvasSize, target);
    final out = await runtime.runShapeModel(input);
    if (out == null) return null;
    final s = out.scores;
    return ShapeAssessment(same: s[0], shape: s[1], proportion: s[2], alignment: s[3], missing: s[4], extra: s[5],
        heat: out.heat);
  }

  /// The model's input: the drawing and the target letter as two interleaved
  /// [res]×[res] channels over the whole pad.
  static Float32List inputFor(List<List<Offset>> paths, double canvasSize, List<List<Pt>> target) {
    final drawn = [
      for (final s in paths)
        if (s.isNotEmpty)
          [for (final o in s) Pt((o.dx / canvasSize).clamp(0.0, 1.0), (o.dy / canvasSize).clamp(0.0, 1.0))],
    ];
    final a = render(drawn, inkWidth), b = render([for (final s in target) densify(s)], targetWidth);
    final input = Float32List(res * res * 2);
    for (int i = 0; i < res * res; i++) {
      input[2 * i] = a[i];
      input[2 * i + 1] = b[i];
    }
    return input;
  }

  /// Evenly spaced points along a polyline, both ends kept (gen.densify).
  static List<Pt> densify(List<Pt> s, [double step = step]) {
    if (s.length < 2) return List.of(s);
    final lens = <double>[0];
    for (int i = 1; i < s.length; i++) {
      lens.add(lens.last + math.sqrt(math.pow(s[i].x - s[i - 1].x, 2) + math.pow(s[i].y - s[i - 1].y, 2)));
    }
    final total = lens.last;
    if (total < 1e-9) return [s.first];
    final n = math.max(2, (total / step).ceil() + 1);
    final out = <Pt>[];
    int j = 0;
    for (int k = 0; k < n; k++) {
      final t = total * k / (n - 1);
      while (j < s.length - 2 && lens[j + 1] < t) { j++; }
      final seg = lens[j + 1] - lens[j];
      final u = seg <= 0 ? 0.0 : ((t - lens[j]) / seg).clamp(0.0, 1.0);
      out.add(Pt(s[j].x + (s[j + 1].x - s[j].x) * u, s[j].y + (s[j + 1].y - s[j].y) * u));
    }
    return out;
  }

  /// Anti-aliased lines exactly as gen.render draws them: a pixel is
  /// clamp(w/2 + 0.5 − d, 0, 1), d = pixel-centre distance to the nearest
  /// segment in pixels. Row-major [size]×[size].
  static Float32List render(List<List<Pt>> strokes, double widthPx, [int size = res]) {
    final img = Float32List(size * size);
    final r = widthPx / 2 + 0.5, reach = r / size;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      double minX = s.first.x, maxX = minX, minY = s.first.y, maxY = minY;
      for (final p in s) {
        minX = math.min(minX, p.x); maxX = math.max(maxX, p.x);
        minY = math.min(minY, p.y); maxY = math.max(maxY, p.y);
      }
      for (int row = 0; row < size; row++) {
        final gy = (row + 0.5) / size;
        if (gy < minY - reach || gy > maxY + reach) continue;
        for (int col = 0; col < size; col++) {
          final gx = (col + 0.5) / size;
          if (gx < minX - reach || gx > maxX + reach) continue;
          double best = double.infinity;
          if (s.length == 1) {
            best = math.sqrt(math.pow(gx - s[0].x, 2) + math.pow(gy - s[0].y, 2));
          } else {
            for (int i = 0; i + 1 < s.length; i++) {
              final ax = s[i].x, ay = s[i].y, abx = s[i + 1].x - ax, aby = s[i + 1].y - ay;
              var l2 = abx * abx + aby * aby;
              if (l2 == 0) l2 = 1e-12;
              final px = gx - ax, py = gy - ay;
              final t = ((px * abx + py * aby) / l2).clamp(0.0, 1.0);
              final dx = px - t * abx, dy = py - t * aby;
              final d = dx * dx + dy * dy;
              if (d < best) best = d;
            }
            best = math.sqrt(best);
          }
          final v = (r - best * size).clamp(0.0, 1.0);
          final idx = row * size + col;
          if (v > img[idx]) img[idx] = v;
        }
      }
    }
    return img;
  }
}
