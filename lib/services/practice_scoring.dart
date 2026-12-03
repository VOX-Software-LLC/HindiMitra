import '../services/stroke_evaluator.dart';

/// Practice-only marks for the Random letter screen. A learner writes a letter
/// from memory with no guide, so a close attempt should count. This only
/// applies here: the marks used everywhere else (lessons, tests, progress) are
/// unchanged.
int practiceAccuracy(EvaluationResult r) {
  if (r.accuracy >= 100) return 100;
  // Lift every score a little, and more the closer it already is.
  return (r.accuracy * 1.2 + 12).round().clamp(0, 100);
}

/// Stars for a practice score: generous thresholds.
int practiceStars(int accuracy) => accuracy >= 75 ? 3 : accuracy >= 55 ? 2 : accuracy >= 35 ? 1 : 0;
