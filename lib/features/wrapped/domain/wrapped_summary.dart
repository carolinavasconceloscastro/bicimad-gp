import '../../../core/utils/decimal_amount.dart';
import '../../trips/domain/trip.dart';
import 'station_district_lookup.dart';

class WrappedPlaceCount {
  const WrappedPlaceCount({required this.name, required this.count});

  final String name;
  final int count;
}

class WrappedRouteCount {
  const WrappedRouteCount({
    required this.originName,
    required this.destinationName,
    required this.count,
    required this.bestDurationSeconds,
  });

  final String originName;
  final String destinationName;
  final int count;
  final int bestDurationSeconds;
}

/// Personal Wrapped figures computed on the device from the user's journeys.
class WrappedSummary {
  const WrappedSummary({
    required this.year,
    required this.totalTrips,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    required this.longestTripSeconds,
    required this.activeDays,
    required this.longestStreakDays,
    required this.climbedMeters,
    required this.distinctStations,
    required this.distinctRoutes,
    required this.nightTrips,
    required this.earlyTrips,
    required this.winterTrips,
    required this.summerTrips,
    required this.tripsByMonth,
    required this.favoriteHour,
    required this.favoriteWeekday,
    required this.favoriteStation,
    required this.topStations,
    required this.favoriteRoute,
    required this.roundTripRouteShare,
    required this.favoriteBikeId,
    required this.favoriteBikeTrips,
    required this.totalCost,
    required this.districtCodes,
  });

  /// Journeys starting between 21:00 and 06:59 count as night journeys.
  static const nightStartHour = 21;
  static const nightEndHour = 7;

  final int year;
  final int totalTrips;
  final double totalDistanceMeters;
  final int totalDurationSeconds;
  final int longestTripSeconds;
  final int activeDays;
  final int longestStreakDays;
  final double climbedMeters;
  final int distinctStations;
  final int distinctRoutes;
  final int nightTrips;
  final int earlyTrips;
  final int winterTrips;
  final int summerTrips;

  /// Twelve values, January first.
  final List<int> tripsByMonth;
  final int? favoriteHour;

  /// 1 = Monday ... 7 = Sunday, as [DateTime.weekday].
  final int? favoriteWeekday;
  final WrappedPlaceCount? favoriteStation;

  /// Up to three most used stations, most used first.
  final List<WrappedPlaceCount> topStations;
  final WrappedRouteCount? favoriteRoute;

  /// Share of journeys on the favourite route and its way back, 0 to 1.
  final double roundTripRouteShare;
  final String? favoriteBikeId;
  final int favoriteBikeTrips;
  final String? totalCost;
  final Set<String> districtCodes;

  bool get isEmpty => totalTrips == 0;

  int get dayTrips => totalTrips - nightTrips;

  double? get averageTripSeconds =>
      totalTrips == 0 ? null : totalDurationSeconds / totalTrips;

  double? get equivalentAverageSpeedKmh => totalDurationSeconds <= 0
      ? null
      : totalDistanceMeters / totalDurationSeconds * 3.6;

  /// Month (1-12) with the most journeys; the earliest month wins ties.
  int? get strongestMonth {
    var best = 0;
    int? month;
    for (var index = 0; index < tripsByMonth.length; index++) {
      if (tripsByMonth[index] > best) {
        best = tripsByMonth[index];
        month = index + 1;
      }
    }
    return month;
  }

  static bool isNightHour(int hour) =>
      hour >= nightStartHour || hour < nightEndHour;

  factory WrappedSummary.fromJourneys({
    required int year,
    required Iterable<Trip> journeys,
    StationDistrictLookup? districts,
    double? Function(Trip journey)? netElevationOf,
  }) {
    final valid =
        journeys
            .where(
              (journey) =>
                  journey.durationSeconds > 0 &&
                  journey.originStationId != journey.destinationStationId &&
                  journey.startedAt.toLocal().year == year,
            )
            .toList(growable: false)
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    final tripsByMonth = List<int>.filled(12, 0);
    final hours = <int, int>{};
    final weekdays = <int, int>{};
    final days = <DateTime>{};
    final stationCounts = <String, int>{};
    final stationNames = <String, String>{};
    final routes = <String, _RouteAccumulator>{};
    final bikes = <String, int>{};
    final districtCodes = <String>{};
    final costs = <String?>[];
    var distance = 0.0;
    var duration = 0;
    var longest = 0;
    var climbed = 0.0;
    var night = 0;
    var early = 0;
    var winter = 0;
    var summer = 0;

    for (final journey in valid) {
      final local = journey.startedAt.toLocal();
      tripsByMonth[local.month - 1] += 1;
      hours[local.hour] = (hours[local.hour] ?? 0) + 1;
      weekdays[local.weekday] = (weekdays[local.weekday] ?? 0) + 1;
      days.add(DateTime(local.year, local.month, local.day));
      distance += journey.directDistanceMeters ?? 0;
      duration += journey.durationSeconds;
      if (journey.durationSeconds > longest) longest = journey.durationSeconds;
      final elevation =
          netElevationOf?.call(journey) ?? journey.netElevationMeters;
      if (elevation != null && elevation > 0) {
        climbed += elevation;
      }
      if (isNightHour(local.hour)) {
        night += 1;
      }
      if (local.hour >= 6 && local.hour < 9) {
        early += 1;
      }
      if (local.month == 12 || local.month <= 2) {
        winter += 1;
      }
      if (local.month >= 6 && local.month <= 8) {
        summer += 1;
      }

      for (final (id, name) in [
        (journey.originStationId, journey.originStationName),
        (journey.destinationStationId, journey.destinationStationName),
      ]) {
        stationCounts[id] = (stationCounts[id] ?? 0) + 1;
        stationNames[id] = name;
        final district = districts?.districtFor(
          stationId: id,
          stationName: name,
        );
        if (district != null) {
          districtCodes.add(district);
        }
      }

      final routeKey =
          '${journey.originStationId}>${journey.destinationStationId}';
      routes
          .putIfAbsent(
            routeKey,
            () => _RouteAccumulator(
              originId: journey.originStationId,
              destinationId: journey.destinationStationId,
              originName: journey.originStationName,
              destinationName: journey.destinationStationName,
            ),
          )
          .add(journey.durationSeconds);

      for (final bikeId in journey.bikeIds) {
        bikes[bikeId] = (bikes[bikeId] ?? 0) + 1;
      }
      if (journey.stageDetails.isEmpty) {
        costs.add(journey.tripCost);
      } else {
        costs.addAll(journey.stageDetails.map((stage) => stage.tripCost));
      }
    }

    final favoriteStationId = _maxKey(stationCounts);
    final favoriteRoute = routes.values.isEmpty
        ? null
        : (routes.values.toList()..sort((a, b) {
                final byCount = b.count.compareTo(a.count);
                return byCount != 0 ? byCount : a.best.compareTo(b.best);
              }))
              .first;
    final returnRoute = favoriteRoute == null
        ? null
        : routes['${favoriteRoute.destinationId}>${favoriteRoute.originId}'];
    final favoriteBikeId = _maxKey(bikes);

    return WrappedSummary(
      year: year,
      totalTrips: valid.length,
      totalDistanceMeters: distance,
      totalDurationSeconds: duration,
      longestTripSeconds: longest,
      activeDays: days.length,
      longestStreakDays: _longestStreak(days),
      climbedMeters: climbed,
      distinctStations: stationCounts.length,
      distinctRoutes: routes.length,
      nightTrips: night,
      earlyTrips: early,
      winterTrips: winter,
      summerTrips: summer,
      tripsByMonth: List.unmodifiable(tripsByMonth),
      favoriteHour: _maxKey(hours),
      favoriteWeekday: _maxKey(weekdays),
      favoriteStation: favoriteStationId == null
          ? null
          : WrappedPlaceCount(
              name: stationNames[favoriteStationId]!,
              count: stationCounts[favoriteStationId]!,
            ),
      topStations: List.unmodifiable(
        (stationCounts.entries.toList()..sort((a, b) {
              final byCount = b.value.compareTo(a.value);
              return byCount != 0 ? byCount : a.key.compareTo(b.key);
            }))
            .take(3)
            .map(
              (entry) => WrappedPlaceCount(
                name: stationNames[entry.key]!,
                count: entry.value,
              ),
            ),
      ),
      favoriteRoute: favoriteRoute == null
          ? null
          : WrappedRouteCount(
              originName: favoriteRoute.originName,
              destinationName: favoriteRoute.destinationName,
              count: favoriteRoute.count,
              bestDurationSeconds: favoriteRoute.best,
            ),
      roundTripRouteShare: valid.isEmpty || favoriteRoute == null
          ? 0
          : (favoriteRoute.count + (returnRoute?.count ?? 0)) / valid.length,
      favoriteBikeId: favoriteBikeId,
      favoriteBikeTrips: favoriteBikeId == null ? 0 : bikes[favoriteBikeId]!,
      totalCost: _safeSum(costs),
      districtCodes: Set.unmodifiable(districtCodes),
    );
  }

  static int _longestStreak(Set<DateTime> days) {
    final sorted = days.toList()..sort();
    var best = 0;
    var current = 0;
    DateTime? previous;
    for (final day in sorted) {
      // Calendar days, robust to daylight saving changes.
      final isNext =
          previous != null &&
          DateTime(previous.year, previous.month, previous.day + 1) == day;
      current = isNext ? current + 1 : 1;
      if (current > best) {
        best = current;
      }
      previous = day;
    }
    return best;
  }

  /// Key with the highest count; the smallest key wins ties so the result
  /// does not depend on iteration order.
  static K? _maxKey<K extends Comparable<dynamic>>(Map<K, int> counts) {
    K? bestKey;
    var best = 0;
    for (final entry in counts.entries) {
      if (entry.value > best ||
          (entry.value == best &&
              bestKey != null &&
              entry.key.compareTo(bestKey) < 0)) {
        best = entry.value;
        bestKey = entry.key;
      }
    }
    return bestKey;
  }

  /// Sum of the known costs; journeys without cost data are skipped.
  static String? _safeSum(List<String?> values) {
    try {
      return sumDecimalAmounts(values.whereType<String>());
    } on FormatException {
      return null;
    }
  }
}

class _RouteAccumulator {
  _RouteAccumulator({
    required this.originId,
    required this.destinationId,
    required this.originName,
    required this.destinationName,
  });

  final String originId;
  final String destinationId;
  final String originName;
  final String destinationName;
  int count = 0;
  int best = 1 << 30;

  void add(int durationSeconds) {
    count += 1;
    if (durationSeconds < best) {
      best = durationSeconds;
    }
  }
}
