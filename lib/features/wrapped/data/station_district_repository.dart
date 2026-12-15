import 'dart:convert';

import 'package:flutter/services.dart';

/// Loads the bundled station to district table built by
/// tools/station_districts/build_station_districts.py.
class StationDistrictRepository {
  StationDistrictRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const assetPath = 'assets/data/station_districts.json';

  final AssetBundle _bundle;
  Future<Map<String, Object?>>? _cached;

  Future<Map<String, Object?>> load() =>
      _cached ??= _load().catchError((Object error, StackTrace stackTrace) {
        _cached = null;
        Error.throwWithStackTrace(error, stackTrace);
      });

  Future<Map<String, Object?>> _load() async {
    final decoded = jsonDecode(await _bundle.loadString(assetPath));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid station district table.');
    }
    return decoded;
  }
}
