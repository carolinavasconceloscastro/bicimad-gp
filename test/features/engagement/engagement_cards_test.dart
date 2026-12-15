import 'package:bicimad_social/features/achievements/domain/achievement.dart';
import 'package:bicimad_social/features/engagement/domain/weekly_streak.dart';
import 'package:bicimad_social/features/engagement/presentation/engagement_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('muestra la racha y el proximo objetivo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EngagementRow(
            streak: const WeeklyStreak(
              current: 3,
              best: 5,
              activeThisWeek: true,
            ),
            goal: AchievementProgress(
              definition: pitStopsAchievement,
              progress: 8,
              unlocks: {AchievementLevelId.graphite: DateTime(2026, 7, 1)},
              relatedJourneys: const [],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('weekly-streak-card')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Tu mejor racha: 5'), findsOneWidget);
    expect(find.text('Te faltan 2 pit stops para Bronce'), findsOneWidget);
  });

  testWidgets('avisa cuando la racha esta en riesgo', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EngagementRow(
            streak: WeeklyStreak(current: 2, best: 2, activeThisWeek: false),
            goal: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Pedalea antes del domingo para no perderla'),
      findsOneWidget,
    );
  });
}
