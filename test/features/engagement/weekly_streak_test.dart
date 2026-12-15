import 'package:bicimad_social/features/engagement/domain/weekly_streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Miércoles 16/12/2026.
  final now = DateTime(2026, 12, 16, 10);

  test('sin viajes no hay racha', () {
    final streak = WeeklyStreak.fromTripStarts(const [], now: now);
    expect(streak.current, 0);
    expect(streak.best, 0);
    expect(streak.atRisk, isFalse);
  });

  test('cuenta semanas seguidas hasta la actual', () {
    final streak = WeeklyStreak.fromTripStarts([
      DateTime(2026, 12, 14, 8), // lunes de esta semana
      DateTime(2026, 12, 9, 8),
      DateTime(2026, 12, 6, 23), // domingo de hace dos semanas
      DateTime(2026, 11, 2, 8), // racha anterior, cortada
    ], now: now);
    expect(streak.current, 3);
    expect(streak.best, 3);
    expect(streak.activeThisWeek, isTrue);
    expect(streak.atRisk, isFalse);
  });

  test('sigue viva pero en riesgo si esta semana aun no hay viaje', () {
    final streak = WeeklyStreak.fromTripStarts([
      DateTime(2026, 12, 10, 8),
      DateTime(2026, 12, 3, 8),
    ], now: now);
    expect(streak.current, 2);
    expect(streak.atRisk, isTrue);
  });

  test('se rompe si la semana pasada quedo vacia', () {
    final streak = WeeklyStreak.fromTripStarts([
      DateTime(2026, 12, 2, 8),
      DateTime(2026, 11, 25, 8),
      DateTime(2026, 11, 18, 8),
    ], now: now);
    expect(streak.current, 0);
    expect(streak.best, 3);
  });

  test('varios viajes en la misma semana cuentan una vez', () {
    final streak = WeeklyStreak.fromTripStarts([
      DateTime(2026, 12, 14, 8),
      DateTime(2026, 12, 15, 8),
      DateTime(2026, 12, 16, 8),
    ], now: now);
    expect(streak.current, 1);
  });
}
