import 'dart:typed_data';

/// No TensorFlow Lite here (web): the shape model is unavailable.
Future<({List<double> scores, List<double> heat})?> runShapeModel(Float32List input) async => null;
