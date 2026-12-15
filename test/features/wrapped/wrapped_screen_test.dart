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
          ),
        ),
      ),
    );

    expect(find.text('Tu 2026 en BiciMAD'), findsOneWidget);
    Future<void> next() async {
      await tester.tapAt(
        tester.getCenter(find.byType(WrappedStory)) + const Offset(150, 0),
      );
      await tester.pump();
    }

    await next();
    expect(find.text('25'), findsOneWidget);
    expect(find.textContaining('Sigue a más gente'), findsOneWidget);
    await next();
    expect(find.text('37,5 km'), findsOneWidget);
    await next();
    expect(find.text('Tu mes fuerte: marzo'), findsOneWidget);
    await next();
    expect(find.text('1 - Metro Sol'), findsOneWidget);
    await next();
    expect(find.text('Ave nocturna'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await next();
    }
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.text('BiciMAD 2026'), findsOneWidget);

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
}
