import 'dart:convert';
import 'dart:io';

import 'package:bicimad_social/features/trips/domain/trip.dart';
import 'package:bicimad_social/features/wrapped/domain/station_district_lookup.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_extras.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_network.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_report.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WrappedSummary', () {
    test('cuenta solo trayectos válidos del año en hora local', () {
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          _trip('a', DateTime(2026, 1, 1, 9)),
          _trip('b', DateTime(2026, 12, 31, 23, 30)),
          _trip('old', DateTime(2025, 12, 31, 23, 59)),
          _trip('loop', DateTime(2026, 3, 1), destination: 'S1'),
          _trip('zero', DateTime(2026, 3, 1), duration: 0),
        ],
      );

      expect(summary.totalTrips, 2);
      expect(summary.tripsByMonth.first, 1);
      expect(summary.tripsByMonth.last, 1);
      expect(summary.totalDistanceMeters, 2000);
      expect(summary.totalDurationSeconds, 1200);
    });

    test('calcula racha, noche, madrugada, invierno y verano', () {
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          _trip('1', DateTime(2026, 3, 28, 22)),
          _trip('2', DateTime(2026, 3, 29, 23)), // cambio de hora en Europa
          _trip('3', DateTime(2026, 3, 30, 6, 59)),
          _trip('4', DateTime(2026, 3, 30, 7)),
          _trip('5', DateTime(2026, 4, 2, 8)),
          _trip('6', DateTime(2026, 7, 2, 12)),
          _trip('7', DateTime(2026, 12, 2, 12)),
        ],
      );

      expect(summary.longestStreakDays, 3);
      expect(summary.activeDays, 6);
      expect(summary.nightTrips, 3);
      expect(summary.dayTrips, 4);
      expect(summary.earlyTrips, 3);
      expect(summary.winterTrips, 1);
      expect(summary.summerTrips, 1);
      expect(summary.strongestMonth, 3);
    });

    test('elige estación, ruta y bici favoritas y suma costes', () {
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          _trip(
            '1',
            DateTime(2026, 5, 1),
            duration: 500,
            bike: '7',
            cost: '0,50',
          ),
          _trip(
            '2',
            DateTime(2026, 5, 2),
            duration: 400,
            bike: '7',
            cost: '0.50',
          ),
          _trip(
            '3',
            DateTime(2026, 5, 3),
            origin: 'S2',
            destination: 'S1',
            bike: '9',
            cost: '0',
          ),
          _trip('4', DateTime(2026, 5, 4), origin: 'S3', destination: 'S2'),
        ],
      );

      expect(summary.favoriteStation?.name, 'Estación S2');
      expect(summary.favoriteStation?.count, 4);
      expect(summary.favoriteRoute?.originName, 'Estación S1');
      expect(summary.favoriteRoute?.count, 2);
      expect(summary.favoriteRoute?.bestDurationSeconds, 400);
      expect(summary.roundTripRouteShare, 0.75);
      expect(summary.favoriteBikeId, '7');
      expect(summary.favoriteBikeTrips, 2);
      expect(summary.totalCost, '1.00');
      expect(summary.distinctRoutes, 3);
      expect(summary.distinctStations, 3);
    });

    test('suma solo el desnivel positivo y usa el cálculo de terreno', () {
      final journeys = [
        _trip('1', DateTime(2026, 5, 1), elevation: 12),
        _trip('2', DateTime(2026, 5, 2), elevation: -20),
        _trip('3', DateTime(2026, 5, 3)),
      ];
      expect(
        WrappedSummary.fromJourneys(
          year: 2026,
          journeys: journeys,
        ).climbedMeters,
        12,
      );
      expect(
        WrappedSummary.fromJourneys(
          year: 2026,
          journeys: journeys,
          netElevationOf: (journey) => journey.id == '3' ? 5 : null,
        ).climbedMeters,
        17,
      );
    });

    test('asigna distritos con la tabla de estaciones', () {
      final lookup = StationDistrictLookup(
        catalog: null,
        districtByStationId: const {'S1': '01', 'S2': '02', 'S3': 'PZ'},
        districtNames: const {
          '01': 'Centro',
          '02': 'Arganzuela',
          'PZ': 'Pozuelo',
        },
      );
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          _trip('1', DateTime(2026, 5, 1)),
          _trip('2', DateTime(2026, 5, 2), origin: 'S3', destination: 'S4'),
        ],
        districts: lookup,
      );

      expect(summary.districtCodes, {'01', '02', 'PZ'});
      expect(lookup.madridDistrictCount, 2);
    });
  });

  group('WrappedReport', () {
    test('sin red no hay puestos ni premios de red', () {
      final report = WrappedReport.build(
        summary: _summaryWith(trips: 40, nightHour: 22),
        network: WrappedNetwork(
          entries: [_entry('b', trips: 10)],
          districtChampions: const [],
        ),
      );

      expect(report.hasNetwork, isFalse);
      expect(report.networkSize, 1);
      expect(report.awards.map((a) => a.id), contains(WrappedAwardId.nightOwl));
      expect(
        report.awards.where((a) => a.scope == WrappedAwardScope.network),
        isEmpty,
      );
    });

    test('calcula el puesto con los datos del móvil y no los del servidor', () {
      final report = WrappedReport.build(
        summary: _summaryWith(trips: 30),
        network: WrappedNetwork(
          entries: [
            _entry('me', trips: 1, isCurrentUser: true),
            _entry('b', trips: 50),
            _entry('c', trips: 20),
            _entry('d', trips: 10),
            _entry('inactive', trips: 0),
          ],
          districtChampions: const [],
        ),
      );

      final rank = report.ranks[WrappedMetric.trips]!;
      expect(rank.position, 2);
      expect(rank.total, 4);
      expect(rank.beatsPercent, 67);
      expect(report.networkSize, 4);
    });

    test('premios de red solo al líder estricto y campeón de distrito', () {
      final report = WrappedReport.build(
        summary: _summaryWith(trips: 40, stationsPerTrip: true),
        network: WrappedNetwork(
          entries: [
            _entry('b', trips: 10, stations: 5),
            _entry('c', trips: 10, stations: 5, climbed: 9999),
          ],
          districtChampions: const [
            WrappedDistrictChampion(
              districtCode: '01',
              districtName: 'Centro',
              userId: 'me',
              displayName: 'Yo',
              avatarKey: '1.png',
              isCurrentUser: true,
              routeWins: 4,
              contestedRoutes: 6,
            ),
            WrappedDistrictChampion(
              districtCode: '02',
              districtName: 'Arganzuela',
              userId: 'c',
              displayName: 'C',
              avatarKey: '1.png',
              isCurrentUser: false,
              routeWins: 3,
              contestedRoutes: 3,
            ),
          ],
        ),
      );

      final ids = report.awards.map((award) => award.id).toList();
      expect(ids.first, WrappedAwardId.districtChampion);
      expect(report.awards.first.detail, 'Centro');
      expect(ids, contains(WrappedAwardId.explorer));
      expect(ids, isNot(contains(WrappedAwardId.climber)));
    });

    test('muestra como mucho cinco premios', () {
      final journeys = [
        for (var day = 0; day < 40; day++)
          _trip(
            '$day',
            DateTime(2026, 1, 1 + day, 6),
            bike: '1',
            elevation: 50,
            distance: 500,
          ),
      ];
      final report = WrappedReport.build(
        summary: WrappedSummary.fromJourneys(year: 2026, journeys: journeys),
      );

      expect(report.awards.length, WrappedReport.maximumAwards);
      expect(report.awards.first.id, WrappedAwardId.nightOwl);
    });

    test('alma gemela: el perfil más parecido de la red', () {
      final report = WrappedReport.build(
        summary: _summaryWith(trips: 30),
        network: WrappedNetwork(
          entries: [
            _entry('me', trips: 30, isCurrentUser: true),
            _entry('twin', trips: 32, stations: 1),
            _entry('far', trips: 200, stations: 90, climbed: 5000),
            _entry('few', trips: 3),
          ],
          districtChampions: const [],
        ),
      );

      final soulmate = report.soulmate!;
      expect(soulmate.entry.userId, 'twin');
      expect(soulmate.affinityPercent, greaterThanOrEqualTo(85));
      expect(soulmate.sharedTraits, hasLength(2));
      expect(
        WrappedSoulmate.find(report.summary, [_entry('few', trips: 3)]),
        isNull,
      );
    });

    test('guarda el viaje más largo y la duración media', () {
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          _trip('1', DateTime(2026, 5, 1), duration: 300),
          _trip('2', DateTime(2026, 5, 2), duration: 900),
        ],
      );
      expect(summary.longestTripSeconds, 900);
      expect(summary.averageTripSeconds, 600);
    });

    test('perfil ciclista, reto, podio y quiz', () {
      final summary = WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          for (var day = 1; day <= 9; day++)
            _trip(
              '$day',
              DateTime(2026, 4, day, 7),
              origin: 'X$day',
              elevation: 30,
            ),
        ],
      );
      final archetype = WrappedArchetype.of(summary)!;
      expect(archetype.style, WrappedRiderStyle.explorer);
      expect(archetype.time, WrappedRiderTime.early);

      final challenge = WrappedChallenge.closest(summary, const [])!;
      expect(challenge.awardId, WrappedAwardId.unstoppable);
      expect(challenge.remaining, 5);
      expect(
        WrappedChallenge.closest(summary, const [
          WrappedAward(
            id: WrappedAwardId.unstoppable,
            scope: WrappedAwardScope.personal,
          ),
        ])!.awardId,
        WrappedAwardId.climber,
      );

      final podium = wrappedPodium(
        summary: summary,
        network: WrappedNetwork(
          entries: [
            _entry('a', trips: 50),
            _entry('b', trips: 40),
            _entry('c', trips: 30),
            _entry('d', trips: 1),
          ],
          districtChampions: const [],
        ),
        displayName: 'Yo',
        avatarKey: 'assets/avatar/1.png',
      );
      expect(podium.map((entry) => entry.position), [1, 2, 3, 4]);
      expect(podium.last.isCurrentUser, isTrue);

      for (final trips in [9, 10, 11, 200]) {
        final options = wrappedQuizOptions(trips)!;
        expect(options, contains(trips));
        expect(options.toSet(), hasLength(3));
      }
      expect(wrappedQuizOptions(4), isNull);
    });

    test('un año vacío no da premios', () {
      final report = WrappedReport.build(
        summary: WrappedSummary.fromJourneys(year: 2026, journeys: const []),
      );
      expect(report.summary.isEmpty, isTrue);
      expect(report.awards, isEmpty);
    });
  });

  test('la tabla de distritos cubre todas las estaciones del catálogo', () {
    final catalog =
        jsonDecode(
              File(
                'assets/data/station_catalog_snapshot.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final table =
        jsonDecode(
              File('assets/data/station_districts.json').readAsStringSync(),
            )
            as Map<String, Object?>;
    final stations = (table['stations'] as Map).cast<String, String>();
    final names = (table['districts'] as Map).cast<String, String>();

    for (final station in catalog['stations'] as List) {
      final id = (station as Map)['id'] as String;
      expect(names, contains(stations[id]), reason: 'estación $id');
    }
    expect(names.length, 22);
  });
}

WrappedSummary _summaryWith({
  required int trips,
  int nightHour = 12,
  bool stationsPerTrip = false,
}) {
  return WrappedSummary.fromJourneys(
    year: 2026,
    journeys: [
      for (var index = 0; index < trips; index++)
        _trip(
          '$index',
          DateTime(2026, 2, 1 + index % 27, nightHour),
          origin: stationsPerTrip ? 'X$index' : 'S1',
        ),
    ],
  );
}

WrappedNetworkEntry _entry(
  String id, {
  required int trips,
  bool isCurrentUser = false,
  int stations = 1,
  double climbed = 0,
}) {
  return WrappedNetworkEntry(
    userId: id,
    displayName: id,
    avatarKey: '1.png',
    isCurrentUser: isCurrentUser,
    totalTrips: trips,
    totalDistanceMeters: trips * 1000,
    totalDurationSeconds: trips * 600,
    activeDays: trips,
    climbedMeters: climbed,
    distinctStations: stations,
    nightTrips: 0,
  );
}

Trip _trip(
  String id,
  DateTime startedAt, {
  String origin = 'S1',
  String destination = 'S2',
  int duration = 600,
  double distance = 1000,
  double? elevation,
  String? bike,
  String? cost,
}) {
  return Trip(
    id: id,
    externalId: id,
    userId: 'me',
    originStationId: origin,
    originStationName: 'Estación $origin',
    destinationStationId: destination,
    destinationStationName: 'Estación $destination',
    startedAt: startedAt,
    durationSeconds: duration,
    isShared: false,
    directDistanceMeters: distance,
    netElevationMeters: elevation,
    bikeId: bike,
    tripCost: cost,
  );
}
