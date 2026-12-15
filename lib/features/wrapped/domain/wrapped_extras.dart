import 'station_district_lookup.dart';
import 'wrapped_network.dart';
import 'wrapped_report.dart';
import 'wrapped_summary.dart';

enum WrappedRiderTime { night, early, weekend, weekday }

enum WrappedRiderStyle { routine, explorer, climber, speedster, urban }

/// A shareable identity built from how and when the user rides.
class WrappedArchetype {
  const WrappedArchetype({required this.style, required this.time});

  final WrappedRiderStyle style;
  final WrappedRiderTime time;

  static WrappedArchetype? of(WrappedSummary summary) {
    final trips = summary.totalTrips;
    if (trips == 0) return null;
    final speed = summary.equivalentAverageSpeedKmh ?? 0;
    final style = summary.roundTripRouteShare > 0.5
        ? WrappedRiderStyle.routine
        : summary.distinctStations / trips >= 0.5
        ? WrappedRiderStyle.explorer
        : summary.climbedMeters / trips >= 15
        ? WrappedRiderStyle.climber
        : speed >= 15
        ? WrappedRiderStyle.speedster
        : WrappedRiderStyle.urban;
    final weekday = summary.favoriteWeekday;
    final time = summary.nightTrips / trips > 0.5
        ? WrappedRiderTime.night
        : summary.earlyTrips / trips >= 0.4
        ? WrappedRiderTime.early
        : weekday != null && weekday >= DateTime.saturday
        ? WrappedRiderTime.weekend
        : WrappedRiderTime.weekday;
    return WrappedArchetype(style: style, time: time);
  }
}

enum WrappedChallengeUnit { days, meters, districts, trips }

/// The award the user is closest to, as a goal for next year.
class WrappedChallenge {
  const WrappedChallenge({
    required this.awardId,
    required this.current,
    required this.target,
    required this.unit,
  });

  final WrappedAwardId awardId;
  final int current;
  final int target;
  final WrappedChallengeUnit unit;

  double get progress => (current / target).clamp(0.0, 1.0);
  int get remaining => target - current;

  static WrappedChallenge? closest(
    WrappedSummary summary,
    List<WrappedAward> awards, {
    WrappedAwardRules rules = const WrappedAwardRules(),
  }) {
    final won = awards.map((award) => award.id).toSet();
    final madridDistricts = summary.districtCodes
        .where((code) => code != StationDistrictLookup.outsideMadridCode)
        .length;
    final candidates =
        [
          WrappedChallenge(
            awardId: WrappedAwardId.unstoppable,
            current: summary.longestStreakDays,
            target: rules.unstoppableDays,
            unit: WrappedChallengeUnit.days,
          ),
          WrappedChallenge(
            awardId: WrappedAwardId.climber,
            current: summary.climbedMeters.round(),
            target: rules.climberMeters.round(),
            unit: WrappedChallengeUnit.meters,
          ),
          WrappedChallenge(
            awardId: WrappedAwardId.districtHopper,
            current: madridDistricts,
            target: rules.districtHopperDistricts,
            unit: WrappedChallengeUnit.districts,
          ),
          WrappedChallenge(
            awardId: WrappedAwardId.loyalBike,
            current: summary.favoriteBikeTrips,
            target: rules.loyalBikeTrips,
            unit: WrappedChallengeUnit.trips,
          ),
        ].where(
          (challenge) =>
              !won.contains(challenge.awardId) &&
              challenge.current > 0 &&
              challenge.current < challenge.target,
        );
    WrappedChallenge? best;
    for (final challenge in candidates) {
      if (best == null || challenge.progress > best.progress) best = challenge;
    }
    return best;
  }
}

class WrappedPodiumEntry {
  const WrappedPodiumEntry({
    required this.displayName,
    required this.avatarKey,
    required this.trips,
    required this.position,
    required this.isCurrentUser,
  });

  final String displayName;
  final String avatarKey;
  final int trips;
  final int position;
  final bool isCurrentUser;
}

/// Top three of the network by journeys, plus the user when not among them.
/// The user's own figure comes from the device, like every other screen.
List<WrappedPodiumEntry> wrappedPodium({
  required WrappedSummary summary,
  required WrappedNetwork network,
  required String displayName,
  required String avatarKey,
}) {
  final rows = [
    for (final entry in network.others.where((e) => e.totalTrips > 0))
      (entry.displayName, entry.avatarKey, entry.totalTrips, false),
    (displayName, avatarKey, summary.totalTrips, true),
  ]..sort((a, b) => b.$3.compareTo(a.$3));
  final podium = <WrappedPodiumEntry>[];
  for (var index = 0; index < rows.length; index++) {
    final (name, avatar, trips, isMe) = rows[index];
    final position = 1 + rows.where((row) => row.$3 > trips).length;
    if (index < 3 || isMe) {
      podium.add(
        WrappedPodiumEntry(
          displayName: name,
          avatarKey: avatar,
          trips: trips,
          position: position,
          isCurrentUser: isMe,
        ),
      );
    }
  }
  return podium;
}

/// Three answers for the "how many trips?" quiz, ascending; one is right.
/// The right one moves between positions so it can't be guessed by place.
List<int>? wrappedQuizOptions(int trips) {
  if (trips < 5) return null;
  final factors = switch (trips % 3) {
    0 => [1.0, 1.4, 1.9],
    1 => [0.6, 1.0, 1.5],
    _ => [0.4, 0.7, 1.0],
  };
  return [for (final factor in factors) (trips * factor).round()];
}
