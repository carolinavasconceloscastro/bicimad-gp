import '../../achievements/domain/achievement.dart';

/// El siguiente objetivo que se muestra en Mi Perfil: la insignia cuyo
/// próximo nivel está más cerca en proporción (efecto "ya casi lo tengo").
/// Devuelve `null` si todo está completado o no hay datos.
AchievementProgress? pickNextGoal(Iterable<AchievementProgress> progresses) {
  AchievementProgress? best;
  var bestRatio = -1.0;
  for (final progress in progresses) {
    final next = progress.nextLevel;
    if (next == null || next.threshold <= 0) continue;
    final ratio = (progress.progress / next.threshold).clamp(0.0, 0.999);
    if (ratio > bestRatio ||
        (ratio == bestRatio &&
            best != null &&
            progress.remainingForNext < best.remainingForNext)) {
      best = progress;
      bestRatio = ratio;
    }
  }
  return best;
}

/// Fracción (0..1) del camino hacia el siguiente nivel de [progress].
double nextGoalFraction(AchievementProgress progress) {
  final next = progress.nextLevel;
  if (next == null || next.threshold <= 0) return 1;
  return (progress.progress / next.threshold).clamp(0.0, 1.0);
}
