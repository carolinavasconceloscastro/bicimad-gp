import 'package:bicimad_social/app/providers.dart';
import 'package:bicimad_social/features/rankings/domain/head_to_head.dart';
import 'package:bicimad_social/features/rankings/domain/route_key.dart';
import 'package:bicimad_social/features/rankings/presentation/head_to_head_screen.dart';
import 'package:bicimad_social/features/social/domain/profile_statistics.dart';
import 'package:bicimad_social/features/social/domain/social_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('la cabecera muestra el duelo animado y el marcador', (
    tester,
  ) async {
    const current = SocialProfile(
      userId: 'current',
      username: 'pablo',
      displayName: 'Pablo',
      avatarKey: '1.png',
      isPublic: true,
    );
    const other = SocialProfile(
      userId: 'other',
      username: 'marina',
      displayName: 'Marina',
      avatarKey: '2.png',
      isPublic: true,
    );
    const summary = HeadToHeadSummary(
      entries: [
        HeadToHeadEntry(
          routeKey: RouteKey(originStationId: '1', destinationStationId: '2'),
          originStationName: '1 - Origen',
          destinationStationName: '2 - Destino',
          currentDurationMilliseconds: 60000,
          otherDurationMilliseconds: 70000,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentSocialProfileProvider.overrideWithValue(current),
          socialProfileDetailsProvider.overrideWith(
            (ref, userId) async => const SocialProfileDetails(profile: other),
          ),
          headToHeadProvider.overrideWith((ref, userId) async => summary),
        ],
        child: const MaterialApp(home: HeadToHeadScreen(otherUserId: 'other')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('head-to-head-arena')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-rider-current')), findsOneWidget);
    expect(find.byKey(const ValueKey('arena-rider-other')), findsOneWidget);
    // Pablo gana 1-0: se lleva la corona y el veredicto.
    expect(find.byKey(const ValueKey('arena-leader-crown')), findsOneWidget);
    expect(find.text('Vas por delante'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('head-to-head-wins')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('con movimiento reducido muestra la pose final al instante', (
    tester,
  ) async {
    const current = SocialProfile(
      userId: 'current',
      username: 'pablo',
      displayName: 'Pablo',
      avatarKey: '1.png',
      isPublic: true,
    );
    const other = SocialProfile(
      userId: 'other',
      username: 'marina',
      displayName: 'Marina',
      avatarKey: '2.png',
      isPublic: true,
    );
    const summary = HeadToHeadSummary(
      entries: [
        HeadToHeadEntry(
          routeKey: RouteKey(originStationId: '1', destinationStationId: '2'),
          originStationName: '1 - Origen',
          destinationStationName: '2 - Destino',
          currentDurationMilliseconds: 80000,
          otherDurationMilliseconds: 70000,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentSocialProfileProvider.overrideWithValue(current),
          socialProfileDetailsProvider.overrideWith(
            (ref, userId) async => const SocialProfileDetails(profile: other),
          ),
          headToHeadProvider.overrideWith((ref, userId) async => summary),
        ],
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: HeadToHeadScreen(otherUserId: 'other')),
        ),
      ),
    );
    // Dos frames: los datos asincronos y el primer pintado. Sin esperar a
    // ninguna animacion, ya esta todo en su estado final.
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('arena-leader-crown')), findsOneWidget);
    expect(find.text('Marina te lleva ventaja'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
