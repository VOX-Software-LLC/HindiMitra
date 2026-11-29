import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hindi_mitra/data/models.dart';
import 'package:hindi_mitra/services/shape_model.dart';
import 'package:hindi_mitra/services/stroke_evaluator.dart';

/// The app must feed the shape model exactly the pixels it was trained on,
/// and the model's view must blend into grading the way it promises.
void main() {
  test('the app draws model input exactly like the training generator', () {
    final fixture = jsonDecode(File('test/fixtures/shape_model_render.json').readAsStringSync()) as List;
    expect(fixture, isNotEmpty);
    for (final f in fixture.cast<Map>()) {
      final strokes = [
        for (final s in f['strokes'] as List) [for (final p in s as List) Pt((p[0] as num).toDouble(), (p[1] as num).toDouble())],
      ];
      final got = ShapeModel.render(strokes, (f['width'] as num).toDouble());
      final want = (f['pixels'] as List).cast<num>();
      expect(got.length, want.length);
      double worst = 0;
      for (int i = 0; i < want.length; i++) {
        final d = (got[i] - want[i]).abs();
        if (d > worst) worst = d;
      }
      expect(worst, lessThan(1e-3), reason: 'letter ${f['letterId']}');
    }
  });

  test('the model file ships with the app and is small', () {
    final f = File('assets/models/letter_shape.tflite');
    expect(f.existsSync(), isTrue);
    expect(f.lengthSync(), lessThan(3 * 1024 * 1024));
  });

  test('input has the drawing and the target letter as two channels', () {
    final target = [
      [const Pt(0.2, 0.2), const Pt(0.8, 0.2)],
    ];
    final input = ShapeModel.inputFor([
      [const Offset(20, 80), const Offset(80, 80)],
    ], 100, target);
    expect(input.length, 64 * 64 * 2);
    double drawing = 0, letter = 0;
    for (int i = 0; i < 64 * 64; i++) { drawing += input[2 * i]; letter += input[2 * i + 1]; }
    expect(drawing, greaterThan(0));
    expect(letter, greaterThan(0));
    // Row 51 (y = 0.8) holds the drawing, row 12 (y = 0.2) the letter.
    expect(input[2 * (51 * 64 + 32)], greaterThan(0.5));
    expect(input[2 * (12 * 64 + 32) + 1], greaterThan(0.5));
  });

  group('blending the model into grading', () {
    const target = [
      [Pt(0.2, 0.2), Pt(0.8, 0.2)],
      [Pt(0.5, 0.2), Pt(0.5, 0.85)],
    ];
    const strokes = EvaluationResult(3, 0.9, 1, 0, '',
        shapeScore: 0.9, precisionScore: 0.9, proportionScore: 0.9, strokeScore: 1, sizeScore: 1,
        accuracy: 92, strokeHits: [0.95, 0.95], userStrokes: 2, refStrokes: 2);
    List<double> heatOnStroke(int stroke) {
      final heat = List<double>.filled(256, 0);
      for (final p in ShapeModel.densify(target[stroke])) {
        heat[(p.y * 16).floor().clamp(0, 15) * 16 + (p.x * 16).floor().clamp(0, 15)] = 1;
      }
      return heat;
    }

    test('a model that agrees keeps a good letter good', () {
      final r = blendWithShapeModel(strokes, ShapeAssessment(same: 0.99, shape: 0.9, proportion: 0.95, alignment: 0.9,
          missing: 0, extra: 0, heat: List.filled(256, 0)), target);
      expect(r.shapeModelUsed, isTrue);
      expect(r.accuracy, greaterThanOrEqualTo(90));
    });

    test('a missing part found by the model lowers parts drawn and names the stroke', () {
      final r = blendWithShapeModel(strokes, ShapeAssessment(same: 0.95, shape: 0.8, proportion: 0.95, alignment: 0.9,
          missing: 0.35, extra: 0, heat: heatOnStroke(1)), target);
      expect(r.coverageScore, lessThan(strokes.coverageScore));
      expect(r.strokeHits[1], lessThan(r.strokeHits[0]));
      expect(r.accuracy, lessThan(strokes.accuracy));
    });

    test('a letter floating off the lines costs size points and gets a placement tip', () {
      final r = blendWithShapeModel(strokes, ShapeAssessment(same: 0.95, shape: 0.9, proportion: 0.95, alignment: 0.1,
          missing: 0, extra: 0, heat: List.filled(256, 0)), target);
      expect(r.alignmentScore, lessThan(0.2));
      expect(r.sizeScore, lessThan(strokes.sizeScore));
      final tips = improvementTips(r, 'त', max: 7);
      expect(tips.map((t) => t.title), contains('Sit it on the lines'));
    });

    test('direction and stroke count stay with the stroke checks', () {
      final r = blendWithShapeModel(strokes, ShapeAssessment(same: 0.2, shape: 0.1, proportion: 0.1, alignment: 0.1,
          missing: 0.8, extra: 0.8, heat: List.filled(256, 0)), target);
      expect(r.directionScore, strokes.directionScore);
      expect(r.strokeScore, strokes.strokeScore);
    });
  });
}
