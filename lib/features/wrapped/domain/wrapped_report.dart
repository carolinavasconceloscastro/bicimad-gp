import 'station_district_lookup.dart';
import 'wrapped_network.dart';
import 'wrapped_summary.dart';

enum WrappedMetric { trips, distance, duration, climbed, stations }

/// Position of the user in their network for one metric. Only built when the
/// network has at least [WrappedReport.minimumNetworkSize] people, so nobody
/// sees "1 of 1".
class WrappedRank {
  const WrappedRank({
    required this.metric,
    required this.position,
    required this.total,
  });

  final WrappedMetric metric;
  final int position;
  final int total;

  /// Share of the rest of the network the user beats, 0 to 100.
  int get beatsPercent =>
      total <= 1 ? 0 : ((total - position) * 100 / (total - 1)).round();
}

/// What two people's riding has most in common, for the soulmate screen.
enum WrappedTrait {
  tripCount,
  tripDistance,
  tripDuration,
  nightShare,
  climbing,
  stationVariety,
  tripsPerDay,
}

/// The person of the network whose yearly riding profile is closest to the
/// user's. Only aggregate totals are compared.
class WrappedSoulmate {
  const WrappedSoulmate({
    required this.entry,
    required this.affinityPercent,
    required this.sharedTraits,
  });

  /// People with fewer journeys say too little about how they ride.
  static const minimumTrips = 5;

  final WrappedNetworkEntry entry;
  final int affinityPercent;

  /// Up to two traits, most similar first.
  final List<WrappedTrait> sharedTraits;

  static WrappedSoulmate? find(
    WrappedSummary summary,
    Iterable<WrappedNetworkEntry> others,
  ) {
    if (summary.totalTrips < minimumTrips) return null;
    final mine = _profile(
      trips: summary.totalTrips,
      distanceMeters: summary.totalDistanceMeters,
      durationSeconds: summary.totalDurationSeconds,
      activeDays: summary.activeDays,
      nightTrips: summary.nightTrips,
      climbedMeters: summary.climbedMeters,
      stations: summary.distinctStations,
    );
    WrappedSoulmate? best;
    var bestSimilarity = -1.0;
    for (final entry in others) {
      if (entry.totalTrips < minimumTrips) continue;
      final theirs = _profile(
        trips: entry.totalTrips,
        distanceMeters: entry.totalDistanceMeters,
        durationSeconds: entry.totalDurationSeconds,
        activeDays: entry.activeDays,
        nightTrips: entry.nightTrips,
        climbedMeters: entry.climbedMeters,
        stations: entry.distinctStations,
      );
      final differences = {
        for (final trait in WrappedTrait.values)
          trait: _relativeDifference(mine[trait]!, theirs[trait]!),
      };
      final similarity =
          1 -
          differences.values.fold<double>(0, (sum, value) => sum + value) /
              differences.length;
      if (similarity > bestSimilarity ||
          (similarity == bestSimilarity &&
              entry.userId.compareTo(best!.entry.userId) < 0)) {
        bestSimilarity = similarity;
        final ordered = differences.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        best = WrappedSoulmate(
          entry: entry,
          affinityPercent: (similarity * 100).round(),
          sharedTraits: List.unmodifiable(
            ordered.take(2).map((difference) => difference.key),
          ),
        );
      }
    }
    return best;
  }

  static Map<WrappedTrait, double> _profile({
    required int trips,
    required double distanceMeters,
    required int durationSeconds,
    required int activeDays,
    required int nightTrips,
    required double climbedMeters,
    required int stations,
  }) {
    return {
      WrappedTrait.tripCount: trips.toDouble(),
      WrappedTrait.tripDistance: distanceMeters / trips,
      WrappedTrait.tripDuration: durationSeconds / trips,
      WrappedTrait.nightShare: nightTrips / trips,
      WrappedTrait.climbing: climbedMeters / trips,
      WrappedTrait.stationVariety: stations / trips,
      WrappedTrait.tripsPerDay: activeDays == 0 ? 0 : trips / activeDays,
    };
  }

  /// 0 when equal, 1 when one is zero and the other is not.
  static double _relativeDifference(double a, double b) {
    final scale = a.abs() > b.abs() ? a.abs() : b.abs();
    return scale == 0 ? 0 : (a - b).abs() / scale;
  }
}

enum WrappedAwardId {
  districtChampion,
  nightOwl,
  climber,
  explorer,
  lightning,
  unstoppable,
  districtHopper,
  earlyBird,
  winterWarrior,
  creatureOfHabit,
  loyalBike,
  zenRider,
}

enum WrappedAwardScope { personal, network }

class WrappedAward {
  const WrappedAward({required this.id, required this.scope, this.detail});

  final WrappedAwardId id;
  final WrappedAwardScope scope;

  /// Extra context, such as the district name of a district champion.
  final String? detail;
}

/// Thresholds are a first guess; tune them with the real distribution so each
/// award goes to roughly 5-30 % of people.
class WrappedAwardRules {
  const WrappedAwardRules({
    this.minimumTrips = 20,
    this.earlyBirdShare = 0.4,
    this.climberMeters = 1000,
    this.lightningMinimumTrips = 30,
    this.zenMaximumSpeedKmh = 10,
    this.loyalBikeTrips = 5,
    this.winterMinimumTrips = 10,
    this.habitShare = 0.5,
    this.unstoppableDays = 14,
    this.districtHopperDistricts = 10,
  });

  final int minimumTrips;
  final double earlyBirdShare;
  final double climberMeters;
  final int lightningMinimumTrips;
  final double zenMaximumSpeedKmh;
  final int loyalBikeTrips;
  final int winterMinimumTrips;
  final double habitShare;
  final int unstoppableDays;
  final int districtHopperDistricts;
}

class WrappedReport {
  const WrappedReport({
    required this.summary,
    required this.ranks,
    required this.awards,
    required this.network,
    required this.networkSize,
    this.soulmate,
  });

  static const minimumNetworkSize = 3;
  static const maximumAwards = 5;

  final WrappedSummary summary;
  final Map<WrappedMetric, WrappedRank> ranks;

  /// Ordered by rarity, at most [maximumAwards].
  final List<WrappedAward> awards;
  final WrappedNetwork network;

  /// People compared, the user included.
  final int networkSize;

  final WrappedSoulmate? soulmate;

  bool get hasNetwork => ranks.isNotEmpty;

  factory WrappedReport.build({
    required WrappedSummary summary,
    WrappedNetwork network = WrappedNetwork.empty,
    WrappedAwardRules rules = const WrappedAwardRules(),
  }) {
    // The user's own figures come from the device so every screen agrees;
    // the server row for the user is ignored.
    final others = network.others
        .where((entry) => entry.totalTrips > 0)
        .toList(growable: false);
    final networkSize = others.length + 1;
    final hasNetwork = !summary.isEmpty && networkSize >= minimumNetworkSize;

    double mine(WrappedMetric metric) => switch (metric) {
      WrappedMetric.trips => summary.totalTrips.toDouble(),
      WrappedMetric.distance => summary.totalDistanceMeters,
      WrappedMetric.duration => summary.totalDurationSeconds.toDouble(),
      WrappedMetric.climbed => summary.climbedMeters,
      WrappedMetric.stations => summary.distinctStations.toDouble(),
    };
    double theirs(WrappedNetworkEntry entry, WrappedMetric metric) =>
        switch (metric) {
          WrappedMetric.trips => entry.totalTrips.toDouble(),
          WrappedMetric.distance => entry.totalDistanceMeters,
          WrappedMetric.duration => entry.totalDurationSeconds.toDouble(),
          WrappedMetric.climbed => entry.climbedMeters,
          WrappedMetric.stations => entry.distinctStations.toDouble(),
        };

    final ranks = <WrappedMetric, WrappedRank>{
      if (hasNetwork)
        for (final metric in WrappedMetric.values)
          metric: WrappedRank(
            metric: metric,
            position:
                1 +
                others
                    .where((entry) => theirs(entry, metric) > mine(metric))
                    .length,
            total: networkSize,
          ),
    };
    bool leads(WrappedMetric metric) =>
        hasNetwork &&
        mine(metric) > 0 &&
        others.every((entry) => theirs(entry, metric) < mine(metric));

    final awards = <WrappedAward>[];
    void award(WrappedAwardId id, WrappedAwardScope scope, {String? detail}) {
      awards.add(WrappedAward(id: id, scope: scope, detail: detail));
    }

    if (!summary.isEmpty) {
      final trips = summary.totalTrips;
      final enoughTrips = trips >= rules.minimumTrips;
      final speed = summary.equivalentAverageSpeedKmh;

      final championships = network.districtChampions
          .where((champion) => champion.isCurrentUser)
          .toList(growable: false);
      if (championships.isNotEmpty) {
        award(
          WrappedAwardId.districtChampion,
          WrappedAwardScope.network,
          detail: championships
              .map((champion) => champion.districtName)
              .join(', '),
        );
      }
      if (enoughTrips && summary.nightTrips > summary.dayTrips) {
        award(WrappedAwardId.nightOwl, WrappedAwardScope.personal);
      }
      if (leads(WrappedMetric.climbed)) {
        award(WrappedAwardId.climber, WrappedAwardScope.network);
      } else if (summary.climbedMeters >= rules.climberMeters) {
        award(WrappedAwardId.climber, WrappedAwardScope.personal);
      }
      if (leads(WrappedMetric.stations)) {
        award(WrappedAwardId.explorer, WrappedAwardScope.network);
      }
      final othersSpeeds = others
          .where((entry) => entry.totalTrips >= rules.lightningMinimumTrips)
          .map((entry) => entry.equivalentAverageSpeedKmh)
          .whereType<double>();
      if (hasNetwork &&
          speed != null &&
          trips >= rules.lightningMinimumTrips &&
          othersSpeeds.isNotEmpty &&
          othersSpeeds.every((other) => other < speed)) {
        award(WrappedAwardId.lightning, WrappedAwardScope.network);
      }
      if (summary.longestStreakDays >= rules.unstoppableDays) {
        award(WrappedAwardId.unstoppable, WrappedAwardScope.personal);
      }
      final madridDistricts = summary.districtCodes.where(
        (code) => code != StationDistrictLookup.outsideMadridCode,
      );
      if (madridDistricts.length >= rules.districtHopperDistricts) {
        award(WrappedAwardId.districtHopper, WrappedAwardScope.personal);
      }
      if (enoughTrips && summary.earlyTrips / trips >= rules.earlyBirdShare) {
        award(WrappedAwardId.earlyBird, WrappedAwardScope.personal);
      }
      if (summary.winterTrips >= rules.winterMinimumTrips &&
          summary.winterTrips > summary.summerTrips) {
        award(WrappedAwardId.winterWarrior, WrappedAwardScope.personal);
      }
      if (enoughTrips && summary.roundTripRouteShare > rules.habitShare) {
        award(WrappedAwardId.creatureOfHabit, WrappedAwardScope.personal);
      }
      if (summary.favoriteBikeTrips >= rules.loyalBikeTrips) {
        award(WrappedAwardId.loyalBike, WrappedAwardScope.personal);
      }
      if (enoughTrips && speed != null && speed < rules.zenMaximumSpeedKmh) {
        award(WrappedAwardId.zenRider, WrappedAwardScope.personal);
      }
    }

    // Network awards first (only one person can win them), then by rarity,
    // which is the enum order.
    awards.sort((a, b) {
      final byScope = b.scope.index.compareTo(a.scope.index);
      return byScope != 0 ? byScope : a.id.index.compareTo(b.id.index);
    });

    return WrappedReport(
      summary: summary,
      ranks: Map.unmodifiable(ranks),
      awards: List.unmodifiable(awards.take(maximumAwards)),
      network: network,
      networkSize: hasNetwork ? networkSize : 1,
      soulmate: summary.isEmpty ? null : WrappedSoulmate.find(summary, others),
    );
  }
}
