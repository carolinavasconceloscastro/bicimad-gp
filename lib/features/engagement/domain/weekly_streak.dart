/// Racha semanal: semanas seguidas (de lunes a domingo, hora local) con al
/// menos un viaje.
///
/// La racha sigue "viva" durante la semana en curso aunque todavía no haya
/// viajes en ella: solo se rompe cuando termina una semana vacía. Así el
/// usuario ve qué tiene que hacer para no perderla.
class WeeklyStreak {
  const WeeklyStreak({
    required this.current,
    required this.best,
    required this.activeThisWeek,
  });

  static const empty = WeeklyStreak(current: 0, best: 0, activeThisWeek: false);

  /// Semanas seguidas hasta hoy (incluye la actual si ya tiene viaje).
  final int current;

  /// Racha más larga del histórico.
  final int best;

  /// Si ya hay al menos un viaje esta semana.
  final bool activeThisWeek;

  /// La racha existe pero esta semana todavía no hay viaje: hay que
  /// pedalear antes del domingo para no perderla.
  bool get atRisk => current > 0 && !activeThisWeek;

  factory WeeklyStreak.fromTripStarts(
    Iterable<DateTime> starts, {
    required DateTime now,
  }) {
    final weeks = <int>{for (final start in starts) _weekIndex(start)};
    if (weeks.isEmpty) return empty;
    final sorted = weeks.toList()..sort();

    var best = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      run = sorted[i] == sorted[i - 1] + 1 ? run + 1 : 1;
      if (run > best) best = run;
    }

    final thisWeek = _weekIndex(now);
    final activeThisWeek = weeks.contains(thisWeek);
    var cursor = activeThisWeek ? thisWeek : thisWeek - 1;
    var current = 0;
    while (weeks.contains(cursor)) {
      current++;
      cursor--;
    }
    return WeeklyStreak(
      current: current,
      best: best,
      activeThisWeek: activeThisWeek,
    );
  }

  /// Número de semana absoluto (lunes como inicio) en hora local. Se usa la
  /// fecha civil en UTC para que el cambio de hora no descuadre los días.
  static int _weekIndex(DateTime value) {
    final local = value.toLocal();
    final day = DateTime.utc(local.year, local.month, local.day);
    // 1970-01-05 fue lunes.
    final days = day.difference(DateTime.utc(1970, 1, 5)).inDays;
    return (days / 7).floor();
  }
}
