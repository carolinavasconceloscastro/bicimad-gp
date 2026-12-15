import '../../rankings/domain/head_to_head.dart';

/// La "revancha más fácil" del cara a cara: la ruta que pierdes por menos
/// tiempo (los empates también cuentan, a 0 s). Es el objetivo más
/// alcanzable para darle la vuelta al marcador.
HeadToHeadEntry? easiestRematch(Iterable<HeadToHeadEntry> entries) {
  HeadToHeadEntry? best;
  for (final entry in entries) {
    if (entry.result == HeadToHeadResult.win) continue;
    if (best == null ||
        entry.differenceMilliseconds > best.differenceMilliseconds) {
      best = entry;
    }
  }
  return best;
}
