import 'package:bicimad_social/features/trips/domain/trip.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_report.dart';
import 'package:bicimad_social/features/wrapped/domain/wrapped_summary.dart';
import 'package:bicimad_social/features/wrapped/presentation/wrapped_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el Wrapped se ofrece en diciembre y enero', () {
    expect(wrappedYearOffered(DateTime(2026, 12, 1)), 2026);
    expect(wrappedYearOffered(DateTime(2027, 1, 31)), 2026);
    expect(wrappedYearOffered(DateTime(2026, 11, 30)), isNull);
  });

  testWidgets('recorre la historia hasta la tarjeta para compartir', (
    tester,
  ) async {
    final report = WrappedReport.build(
      summary: WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          for (var day = 1; day <= 25; day++)
            Trip(
              id: '$day',
              externalId: '$day',
              userId: 'me',
              originStationId: 'S1',
              originStationName: '1 - Metro Sol',
              destinationStationId: 'S2',
              destinationStationName: '2 - Metro Callao',
              startedAt: DateTime(2026, 3, day, 23),
              durationSeconds: 300,
              isShared: false,
              directDistanceMeters: 1500,
            ),
        ],
      ),
    );
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WrappedStory(
            report: report,
            displayName: 'Carolina',
            onClose: () => closed = true,
            autoAdvance: null,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Tu 2026 en BiciMAD'), findsOneWidget);
    Future<void> next() async {
      await tester.tapAt(
        tester.getCenter(find.byType(WrappedStory)) + const Offset(150, 0),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
    }

    await next();
    expect(
      find.text('¿Cuántos viajes crees que hiciste este año?'),
      findsOneWidget,
    );
    await tester.tap(find.text('15'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Casi. Fueron 25.'), findsOneWidget);
    expect(find.text('25 ✓'), findsOneWidget);

    await next();
    expect(find.text('25'), findsOneWidget);
    expect(find.textContaining('Sigue a más gente'), findsOneWidget);
    await next();
    expect(find.text('37,5 km'), findsOneWidget);
    expect(find.text('recorridos'), findsOneWidget);
    await next();
    expect(find.text('2,1 h'), findsOneWidget);
    expect(find.textContaining('Viaje medio'), findsOneWidget);
    await next();
    expect(find.text('Tu mes fuerte: marzo'), findsOneWidget);
    await next();
    expect(find.text('1 - Metro Sol'), findsOneWidget);
    await next();
    expect(find.text('Fiel a su ruta nocturno'), findsOneWidget);
    await next();
    expect(find.text('Ave nocturna'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await next();
    }
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.text('MI 2026 EN BICIMAD'), findsOneWidget);
    expect(find.text('Ver otra vez'), findsOneWidget);
    await tester.tap(find.text('Ver otra vez'));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Tu 2026 en BiciMAD'), findsOneWidget);

    await tester.tap(find.byTooltip('Cerrar'));
    expect(closed, isTrue);
  });

  testWidgets('un año sin viajes muestra un aviso', (tester) async {
    final report = WrappedReport.build(
      summary: WrappedSummary.fromJourneys(year: 2026, journeys: const []),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WrappedStory(report: report, displayName: 'X', onClose: () {}),
        ),
      ),
    );
    expect(find.text('Aún no hay viajes'), findsOneWidget);
  });

  testWidgets('avanza sola y se detiene en la tarjeta final', (tester) async {
    final report = WrappedReport.build(
      summary: WrappedSummary.fromJourneys(
        year: 2026,
        journeys: [
          Trip(
            id: '1',
            externalId: '1',
            userId: 'me',
            originStationId: 'S1',
            originStationName: 'A',
            destinationStationId: 'S2',
            destinationStationName: 'B',
            startedAt: DateTime(2026, 3, 1, 12),
            durationSeconds: 300,
            isShared: false,
            directDistanceMeters: 1000,
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WrappedStory(
            report: report,
            displayName: 'X',
            onClose: () {},
            autoAdvance: const Duration(seconds: 1),
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 1100));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Compartir'), findsOneWidget);
  });
}
