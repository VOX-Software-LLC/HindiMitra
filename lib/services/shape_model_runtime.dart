import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// TensorFlow Lite runner for assets/models/letter_shape.tflite. The
/// interpreter is loaded once; if it can't load (no native runtime, e.g. in
/// tests) the model is reported unavailable and never retried.
Future<Interpreter?>? _loading;

Future<Interpreter?> _interpreter() => _loading ??= () async {
      if (kIsWeb) return null;
      try {
        return await Interpreter.fromAsset('assets/models/letter_shape.tflite',
            options: InterpreterOptions()..threads = 2);
      } catch (e) {
        debugPrint('ShapeModel: unavailable ($e)');
        return null;
      }
    }();

Future<({List<double> scores, List<double> heat})?> runShapeModel(Float32List input) async {
  final it = await _interpreter();
  if (it == null) return null;
  try {
    final outs = it.getOutputTensors();
    final buffers = <int, Object>{};
    int? scoresAt, heatAt;
    for (int i = 0; i < outs.length; i++) {
      final shape = outs[i].shape;
      if (shape.length == 2) {
        scoresAt = i;
        buffers[i] = [List<double>.filled(shape[1], 0)];
      } else {
        heatAt = i;
        buffers[i] = [List.generate(shape[1], (_) => List.generate(shape[2], (_) => List<double>.filled(shape[3], 0)))];
      }
    }
    if (scoresAt == null || heatAt == null) return null;
    it.runForMultipleInputs([input.reshape([1, 64, 64, 2])], buffers);
    final scores = List<double>.from((buffers[scoresAt] as List)[0] as List);
    final heat = <double>[
      for (final row in (buffers[heatAt] as List)[0] as List)
        for (final cell in row as List) (cell as List)[0] as double,
    ];
    return (scores: scores, heat: heat);
  } catch (e) {
    debugPrint('ShapeModel: run failed ($e)');
    return null;
  }
}
