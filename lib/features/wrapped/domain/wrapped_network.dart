/// Aggregates of one person of the network for a Wrapped year, as returned by
/// `get_wrapped_network_stats`. Only totals are shared between people.
class WrappedNetworkEntry {
  const WrappedNetworkEntry({
    required this.userId,
    required this.displayName,
    required this.avatarKey,
    required this.isCurrentUser,
    required this.totalTrips,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    required this.activeDays,
    required this.climbedMeters,
    required this.distinctStations,
    required this.nightTrips,
  });

  final String userId;
  final String displayName;
  final String avatarKey;
  final bool isCurrentUser;
  final int totalTrips;
  final double totalDistanceMeters;
  final int totalDurationSeconds;
  final int activeDays;
  final double climbedMeters;
  final int distinctStations;
  final int nightTrips;

  double? get equivalentAverageSpeedKmh => totalDurationSeconds <= 0
      ? null
      : totalDistanceMeters / totalDurationSeconds * 3.6;
}

/// The person of the network who wins the most contested routes that start
/// or end in a district, as returned by `get_wrapped_district_champions`.
class WrappedDistrictChampion {
  const WrappedDistrictChampion({
    required this.districtCode,
    required this.districtName,
    required this.userId,
    required this.displayName,
    required this.avatarKey,
    required this.isCurrentUser,
    required this.routeWins,
    required this.contestedRoutes,
  });

  final String districtCode;
  final String districtName;
  final String userId;
  final String displayName;
  final String avatarKey;
  final bool isCurrentUser;
  final int routeWins;
  final int contestedRoutes;
}

class WrappedNetwork {
  const WrappedNetwork({
    required this.entries,
    required this.districtChampions,
  });

  static const empty = WrappedNetwork(entries: [], districtChampions: []);

  final List<WrappedNetworkEntry> entries;
  final List<WrappedDistrictChampion> districtChampions;

  Iterable<WrappedNetworkEntry> get others =>
      entries.where((entry) => !entry.isCurrentUser);
}
