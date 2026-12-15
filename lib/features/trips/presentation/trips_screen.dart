import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/utils/decimal_amount.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/duration_formatters.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/utils/metric_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/menu_app_bar.dart';
import '../../../shared/widgets/metric_pill.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/trip_sync_progress_banner.dart';
import '../../profile/data/avatar_repository.dart';
import '../domain/trip.dart';
import '../domain/trip_elevation.dart';

const tripRankGoldAccent = Color(0xFFE6B800);
const tripRankSilverAccent = Color(0xFFADB5BD);
const tripRankBronzeAccent = Color(0xFFB56A35);

Color tripRankAccentColor(int rank) => switch (rank) {
  1 => tripRankGoldAccent,
  2 => tripRankSilverAccent,
  3 => tripRankBronzeAccent,
  _ => AppPalette.text,
};

Color tripRankBackgroundColor(int rank) => switch (rank) {
  1 => const Color(0x1FFFD43B),
  2 => const Color(0x1AE4E7EB),
  3 => const Color(0x1FE8B07A),
  _ => Colors.transparent,
};

class TripsScreen extends ConsumerWidget {
  const TripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripsAsync = ref.watch(myTripsProvider);
    final avatarAsync = ref.watch(selectedAvatarProvider);
    final avatarAsset =
        avatarAsync.valueOrNull ?? LocalAvatarRepository.defaultAvatarAsset;
    final elevationCalculator = ref
        .watch(tripElevationCalculatorProvider)
        .valueOrNull;

    return Scaffold(
      appBar: MenuAppBar(
        title: Text(
          tripsAsync.when(
            data: (trips) => 'Mis viajes (${trips.length})',
            loading: () => 'Mis viajes',
            error: (_, _) => 'Mis viajes',
          ),
        ),
      ),
      body: SafeArea(
        child: AsyncStateView<List<Trip>>(
          value: tripsAsync,
          data: (trips) => Column(
            children: [
              const _SyncProgressSection(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => ref
                      .read(authControllerProvider.notifier)
                      .synchronizeTrips(),
                  child: TripsListView(
                    trips: trips,
                    avatarAsset: avatarAsset,
                    elevationCalculator: elevationCalculator,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TripsListView extends StatelessWidget {
  const TripsListView({
    required this.trips,
    required this.avatarAsset,
    this.elevationCalculator,
    super.key,
  });

  final List<Trip> trips;
  final String avatarAsset;
  final TripElevationCalculator? elevationCalculator;

  @override
  Widget build(BuildContext context) {
    final bestByRoute = <String, int>{};
    for (final trip in trips) {
      final key = '${trip.originStationId}\u0000${trip.destinationStationId}';
      final current = bestByRoute[key];
      if (current == null || trip.durationSeconds < current) {
        bestByRoute[key] = trip.durationSeconds;
      }
    }

    return ListView.separated(
      key: const ValueKey('lazy-trips-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: trips.isEmpty ? 1 : trips.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (trips.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('No hay viajes disponibles.'),
            ),
          );
        }
        final trip = trips[index];
        final routeKey =
            '${trip.originStationId}\u0000${trip.destinationStationId}';
        return TripCard(
          key: ValueKey('trip-list-item-${trip.id}'),
          trip: trip,
          isPersonalRecord: bestByRoute[routeKey] == trip.durationSeconds,
          avatarAsset: avatarAsset,
          elevationCalculator: elevationCalculator,
          showInlineRouteMetrics: true,
          onTap: () => context.push(
            '/route-history/'
            '${Uri.encodeComponent(trip.originStationId)}/'
            '${Uri.encodeComponent(trip.destinationStationId)}'
            '?selectedTripId=${Uri.encodeQueryComponent(trip.id)}',
          ),
        );
      },
    );
  }
}

class _SyncProgressSection extends ConsumerWidget {
  const _SyncProgressSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(
      authControllerProvider.select((state) => state.syncProgress),
    );
    if (progress == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: TripSyncProgressBanner(progress: progress),
    );
  }
}

class TripCard extends StatelessWidget {
  const TripCard({
    required this.trip,
    required this.isPersonalRecord,
    required this.avatarAsset,
    this.showRoute = true,
    this.isSelected = false,
    this.embedded = false,
    this.medalRank,
    this.showHistoricalPercentile = false,
    this.showPrice = true,
    this.historicalPercentile,
    this.identityHeader,
    this.elevationCalculator,
    this.showInlineRouteMetrics = false,
    this.onTap,
    super.key,
  });

  final Trip trip;
  final bool isPersonalRecord;
  final String avatarAsset;
  final bool showRoute;
  final bool isSelected;
  final bool embedded;
  final int? medalRank;
  final bool showHistoricalPercentile;
  final bool showPrice;
  final double? historicalPercentile;
  final Widget? identityHeader;
  final TripElevationCalculator? elevationCalculator;
  final bool showInlineRouteMetrics;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final content = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: identityHeader == null
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TripAvatarIcon(assetPath: avatarAsset),
                  const SizedBox(width: 12),
                  Expanded(child: _buildText(textTheme)),
                ],
              )
            : _buildText(textTheme),
      ),
    );

    if (embedded) {
      return SizedBox(
        width: double.infinity,
        child: Material(
          color: isSelected
              ? Color.alphaBlend(
                  colorScheme.error.withValues(alpha: 0.08),
                  colorScheme.surface,
                )
              : medalRank == null
              ? Colors.transparent
              : tripRankBackgroundColor(medalRank!),
          child: DecoratedBox(
            key: ValueKey('trip-card-selection-${trip.id}'),
            decoration: BoxDecoration(
              border: isSelected
                  ? Border.all(color: colorScheme.error, width: 2)
                  : null,
            ),
            child: content,
          ),
        ),
      );
    }

    return Card(
      color: isSelected
          ? Color.alphaBlend(
              colorScheme.error.withValues(alpha: 0.08),
              colorScheme.surface,
            )
          : null,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: colorScheme.error, width: 2),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }

  Widget _buildText(TextTheme textTheme) {
    return _TripCardText(
      trip: trip,
      isPersonalRecord: isPersonalRecord,
      medalRank: medalRank,
      showRoute: showRoute,
      showHistoricalPercentile: showHistoricalPercentile,
      showPrice: showPrice,
      historicalPercentile: historicalPercentile,
      identityHeader: identityHeader,
      elevationCalculator: elevationCalculator,
      showInlineRouteMetrics: showInlineRouteMetrics,
      textTheme: textTheme,
    );
  }
}

class _TripCardText extends StatelessWidget {
  const _TripCardText({
    required this.trip,
    required this.isPersonalRecord,
    required this.medalRank,
    required this.showRoute,
    required this.showHistoricalPercentile,
    required this.showPrice,
    required this.historicalPercentile,
    required this.identityHeader,
    required this.elevationCalculator,
    required this.showInlineRouteMetrics,
    required this.textTheme,
  });

  final Trip trip;
  final bool isPersonalRecord;
  final int? medalRank;
  final bool showRoute;
  final bool showHistoricalPercentile;
  final bool showPrice;
  final double? historicalPercentile;
  final Widget? identityHeader;
  final TripElevationCalculator? elevationCalculator;
  final bool showInlineRouteMetrics;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final segmentDistances = showInlineRouteMetrics
        ? _cardSegmentDistances(trip)
        : const <double?>[];
    final segmentElevations = showInlineRouteMetrics
        ? elevationCalculator?.forTrip(trip).segmentNetMeters
        : null;
    final titleStyle = textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w800,
      height: 1.12,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 28,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  '${formatShortDateTime(trip.startedAt)} - '
                  '${formatShortTime(trip.endedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (showPrice && isPositiveDecimalAmount(trip.tripCost)) ...[
                const SizedBox(width: 8),
                _TripPricePill(tripId: trip.id, tripCost: trip.tripCost!),
              ],
              if (medalRank != null) ...[
                const SizedBox(width: 8),
                TripRankingPlacement(rank: medalRank!),
              ] else if (isPersonalRecord) ...[
                const SizedBox(width: 8),
                const _PersonalRecordPill(),
              ],
            ],
          ),
        ),
        if (identityHeader != null) ...[
          const SizedBox(height: 8),
          identityHeader!,
        ],
        if (showRoute) ...[
          const SizedBox(height: 8),
          _TripRouteStop(name: trip.originStationName, style: titleStyle),
          for (var index = 0; index < trip.pitStops.length; index++) ...[
            _TripRouteArrow(
              showMetrics: showInlineRouteMetrics,
              distanceMeters: showInlineRouteMetrics
                  ? segmentDistances[index]
                  : null,
              elevationMeters: segmentElevations?[index],
            ),
            _TripRouteStop(
              name: trip.pitStops[index].stationName,
              style: titleStyle,
              trailing: _PitStopDurationPill(
                seconds: trip.pitStops[index].durationSeconds,
              ),
            ),
          ],
          _TripRouteArrow(
            showMetrics: showInlineRouteMetrics,
            distanceMeters: showInlineRouteMetrics
                ? segmentDistances.last
                : null,
            elevationMeters: segmentElevations?.last,
          ),
          _TripRouteStop(name: trip.destinationStationName, style: titleStyle),
        ] else if (trip.hasPitStops) ...[
          const SizedBox(height: 8),
          for (final pitStop in trip.pitStops)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: _PitStopSummaryPill(
                stationName: pitStop.stationName,
                durationSeconds: pitStop.durationSeconds,
              ),
            ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (showHistoricalPercentile)
              MetricPill(
                icon: Icons.leaderboard_outlined,
                label: historicalPercentile == null
                    ? 'P--'
                    : 'P${historicalPercentile!.clamp(0, 100).round()}',
                dense: true,
              )
            else if (!showInlineRouteMetrics)
              MetricPill(
                icon: Icons.route_outlined,
                label: formatDistanceMeters(trip.directDistanceMeters),
                dense: true,
              ),
            MetricPill(
              icon: Icons.timer_outlined,
              label: formatDurationSeconds(trip.durationSeconds),
              dense: true,
            ),
            MetricPill(
              icon: Icons.speed_outlined,
              label: formatSpeedKmh(trip.equivalentAverageSpeedKmh),
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: 2),
      ],
    );
  }
}

class _TripPricePill extends StatelessWidget {
  const _TripPricePill({required this.tripId, required this.tripCost});

  final String tripId;
  final String tripCost;

  @override
  Widget build(BuildContext context) {
    return MetricPill(
      key: ValueKey('trip-price-pill-$tripId'),
      icon: Icons.payments_outlined,
      label: '-${formatDecimalEuros(tripCost)}',
      backgroundColor: AppPalette.dangerSurface,
      foregroundColor: AppPalette.dangerText,
      borderColor: AppPalette.dangerBorder,
      dense: true,
    );
  }
}

class _PitStopSummaryPill extends StatelessWidget {
  const _PitStopSummaryPill({
    required this.stationName,
    required this.durationSeconds,
  });

  final String stationName;
  final int durationSeconds;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.centerLeft,
        child: MetricPill(
          icon: Icons.local_gas_station_outlined,
          label: '${formatDurationSeconds(durationSeconds)}  ·  $stationName',
          backgroundColor: AppPalette.tealSurface,
          foregroundColor: AppPalette.tealText,
          borderColor: AppPalette.tealBorder,
          maxWidth: constraints.maxWidth,
          dense: true,
        ),
      ),
    );
  }
}

class TripRankingPlacement extends StatelessWidget {
  const TripRankingPlacement({required this.rank, super.key});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final accent = tripRankAccentColor(rank);
    if (rank > 3) {
      return Text(
        '$rank.º',
        key: ValueKey('trip-rank-position-$rank'),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: accent,
          fontWeight: FontWeight.w900,
        ),
      );
    }

    final (background, foreground, border) = switch (rank) {
      1 => (bicimadArcadeYellow, const Color(0xFF503D00), tripRankGoldAccent),
      2 => (
        const Color(0xFFE4E7EB),
        const Color(0xFF4B5563),
        tripRankSilverAccent,
      ),
      _ => (
        const Color(0xFFE8B07A),
        const Color(0xFF693514),
        tripRankBronzeAccent,
      ),
    };

    return Row(
      key: ValueKey('trip-rank-position-$rank'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$rank.º',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: accent,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 5),
        DecoratedBox(
          key: ValueKey('trip-rank-medal-$rank'),
          decoration: BoxDecoration(
            color: background,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            child: Icon(Icons.workspace_premium, size: 15, color: foreground),
          ),
        ),
      ],
    );
  }
}

class _TripRouteStop extends StatelessWidget {
  const _TripRouteStop({
    required this.name,
    required this.style,
    this.trailing,
  });

  final String name;
  final TextStyle? style;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class _TripRouteArrow extends StatelessWidget {
  const _TripRouteArrow({
    this.showMetrics = false,
    this.distanceMeters,
    this.elevationMeters,
  });

  final bool showMetrics;
  final double? distanceMeters;
  final double? elevationMeters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
          if (showMetrics) ...[
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                formatDistanceWithElevation(distanceMeters, elevationMeters),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

List<double?> _cardSegmentDistances(Trip trip) {
  if (!trip.hasPitStops) return [trip.directDistanceMeters];
  final points = <(double?, double?)>[
    (trip.originLatitude, trip.originLongitude),
    for (final stop in trip.pitStops) (stop.latitude, stop.longitude),
    (trip.destinationLatitude, trip.destinationLongitude),
  ];
  return [
    for (var index = 0; index < points.length - 1; index++)
      points[index].$1 == null ||
              points[index].$2 == null ||
              points[index + 1].$1 == null ||
              points[index + 1].$2 == null
          ? null
          : haversineDistanceMeters(
              fromLatitude: points[index].$1!,
              fromLongitude: points[index].$2!,
              toLatitude: points[index + 1].$1!,
              toLongitude: points[index + 1].$2!,
            ),
  ];
}

class _PitStopDurationPill extends StatelessWidget {
  const _PitStopDurationPill({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    return MetricPill(
      icon: Icons.local_gas_station_outlined,
      label: formatDurationSeconds(seconds),
      backgroundColor: AppPalette.tealSurface,
      foregroundColor: AppPalette.tealText,
      borderColor: AppPalette.tealBorder,
      dense: true,
    );
  }
}

class _PersonalRecordPill extends StatelessWidget {
  const _PersonalRecordPill();

  @override
  Widget build(BuildContext context) {
    const foreground = Color(0xFF503D00);

    return DecoratedBox(
      key: const ValueKey('personal-record-medal'),
      decoration: BoxDecoration(
        color: bicimadArcadeYellow,
        border: Border.all(color: const Color(0xFFE6B800)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: const Icon(Icons.workspace_premium, size: 15, color: foreground),
      ),
    );
  }
}

class _TripAvatarIcon extends StatelessWidget {
  const _TripAvatarIcon({required this.assetPath});

  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 58,
      child: Center(child: ProfileAvatar(assetPath: assetPath, radius: 22)),
    );
  }
}
