import 'package:bicimad_social/features/achievements/domain/achievement.dart';
import 'package:bicimad_social/features/engagement/domain/next_goal.dart';
import 'package:flutter_test/flutter_test.dart';

AchievementProgress p(
  AchievementCategoryDefinition definition,
  int progress,
  Set<AchievementLevelId> unlocked,
) => AchievementProgress(
  definition: definition,
  progress: progress,
  unlocks: {for (final id in unlocked) id: DateTime(2026, 7, 1)},
  relatedJourneys: const [],
);

void main() {
  test('elige la insignia mas cerca de su siguiente nivel', () {
    // pit stops: 8/10 hacia bronce (80 %); veloces: 1/1? ya grafito y 3/10.
    final goal = pickNextGoal([
      p(fastTripsAchievement, 3, {AchievementLevelId.graphite}),
      p(pitStopsAchievement, 8, {AchievementLevelId.graphite}),
    ]);
    expect(goal?.definition.id, pitStopsAchievement.id);
    expect(goal?.remainingForNext, 2);
    expect(nextGoalFraction(goal!), closeTo(0.8, 1e-9));
  });

  test('sin niveles pendientes no hay objetivo', () {
    final done = p(pitStopsAchievement, 120, {...AchievementLevelId.values});
    expect(pickNextGoal([done]), isNull);
    expect(pickNextGoal(const []), isNull);
  });
}
