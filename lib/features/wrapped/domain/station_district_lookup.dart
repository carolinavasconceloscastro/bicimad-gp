import '../../stations/domain/station_catalog.dart';

/// Maps BiciMAD stations to Madrid districts (or the Pozuelo de Alarcón zone).
class StationDistrictLookup {
  const StationDistrictLookup({
    required this.catalog,
    required this.districtByStationId,
    required this.districtNames,
  });

  static const outsideMadridCode = 'PZ';

  final StationCatalog? catalog;
  final Map<String, String> districtByStationId;
  final Map<String, String> districtNames;

  /// Number of districts of the municipality of Madrid.
  int get madridDistrictCount =>
      districtNames.keys.where((code) => code != outsideMadridCode).length;

  String? districtFor({
    required String stationId,
    required String stationName,
  }) {
    final station = catalog?.resolve(
      stationId: stationId,
      stationName: stationName,
    );
    return districtByStationId[station?.id ?? stationId.trim()];
  }

  String nameOf(String districtCode) =>
      districtNames[districtCode] ?? districtCode;

  static StationDistrictLookup fromJson(
    Map<String, Object?> json, {
    required StationCatalog? catalog,
  }) {
    final stations = json['stations'];
    final districts = json['districts'];
    return StationDistrictLookup(
      catalog: catalog,
      districtByStationId: {
        if (stations is Map)
          for (final entry in stations.entries)
            if (entry.value is String)
              entry.key.toString(): entry.value as String,
      },
      districtNames: {
        if (districts is Map)
          for (final entry in districts.entries)
            if (entry.value is String)
              entry.key.toString(): entry.value as String,
      },
    );
  }
}
