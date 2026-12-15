import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/utils/duration_formatters.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../social/domain/social_profile.dart';
import '../../engagement/domain/rematch.dart';
import '../domain/head_to_head.dart';
import 'head_to_head_arena.dart';

enum _HeadToHeadFilter { all, wins, draws, losses }

class HeadToHeadScreen extends ConsumerStatefulWidget {
  const HeadToHeadScreen({required this.otherUserId, super.key});

  final String otherUserId;

  @override
  ConsumerState<HeadToHeadScreen> createState() => _HeadToHeadScreenState();
}

class _HeadToHeadScreenState extends ConsumerState<HeadToHeadScreen> {
  _HeadToHeadFilter _filter = _HeadToHeadFilter.all;

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(currentSocialProfileProvider);
    final other = ref.watch(socialProfileDetailsProvider(widget.otherUserId));
    final summary = ref.watch(headToHeadProvider(widget.otherUserId));
    return Scaffold(
      appBar: AppBar(title: const Text('Cara a cara')),
      body: SafeArea(
        child: summary.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: FilledButton.icon(
              onPressed: () =>
                  ref.invalidate(headToHeadProvider(widget.otherUserId)),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ),
          data: (data) => other.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Center(
              child: Text('No se ha podido cargar este perfil.'),
            ),
            data: (details) {
              if (current == null || details == null) {
                return const Center(child: Text('Perfil no disponible.'));
              }
              return _buildContent(context, current, details.profile, data);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    SocialProfile current,
    SocialProfile other,
    HeadToHeadSummary summary,
  ) {
    if (summary.entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text(
            'Todavía no tenéis recorridos en común',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final filtered = _filteredEntries(summary.entries);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _HeadToHeadHeader(current: current, other: other, summary: summary),
        if (easiestRematch(summary.entries) case final rematch?) ...[
          const SizedBox(height: 10),
          EntranceFadeSlide(
            delay: const Duration(milliseconds: 2100),
            child: _RematchCard(
              entry: rematch,
              otherName: other.displayName,
              onTap: () => context.push(
                '/route-history/${rematch.routeKey.originStationId}/'
                '${rematch.routeKey.destinationStationId}?view=rankings&mode=community',
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        _HeadToHeadFilterBar(
          filter: _filter,
          summary: summary,
          onChanged: (value) => setState(() => _filter = value),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No hay recorridos en este filtro.')),
          )
        else
          for (final (index, entry) in filtered.indexed)
            EntranceFadeSlide(
              key: ValueKey('h2h-${_filter.name}-$index'),
              delay: Duration(milliseconds: 60 * index.clamp(0, 8)),
              child: _HeadToHeadEntryCard(
                entry: entry,
                current: current,
                other: other,
                onTap: () => context.push(
                  '/route-history/${entry.routeKey.originStationId}/'
                  '${entry.routeKey.destinationStationId}?view=rankings&mode=community',
                ),
              ),
            ),
      ],
    );
  }

  List<HeadToHeadEntry> _filteredEntries(List<HeadToHeadEntry> entries) {
    return entries
        .where((entry) {
          return switch (_filter) {
            _HeadToHeadFilter.all => true,
            _HeadToHeadFilter.wins => entry.result == HeadToHeadResult.win,
            _HeadToHeadFilter.draws => entry.result == HeadToHeadResult.draw,
            _HeadToHeadFilter.losses => entry.result == HeadToHeadResult.loss,
          };
        })
        .toList(growable: false);
  }
}

class _HeadToHeadHeader extends StatelessWidget {
  const _HeadToHeadHeader({
    required this.current,
    required this.other,
    required this.summary,
  });

  final SocialProfile current;
  final SocialProfile other;
  final HeadToHeadSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final leader = summary.wins > summary.losses
        ? ArenaLeader.current
        : summary.losses > summary.wins
        ? ArenaLeader.other
        : ArenaLeader.none;
    final (verdict, verdictColor) = switch (leader) {
      ArenaLeader.current => ('Vas por delante', AppPalette.success),
      ArenaLeader.other => (
        '${other.displayName} te lleva ventaja',
        AppPalette.danger,
      ),
      ArenaLeader.none => ('Empate técnico', AppPalette.textMuted),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HeadToHeadArena(
            currentAvatar: current.avatarAsset,
            otherAvatar: other.avatarAsset,
            currentName: current.displayName,
            otherName: other.displayName,
            leader: leader,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _person(
                        context,
                        name: 'Tú',
                        username: current.username,
                        color: HeadToHeadArena.currentColor,
                        align: CrossAxisAlignment.start,
                      ),
                    ),
                    _Scoreboard(summary: summary),
                    Expanded(
                      child: _person(
                        context,
                        name: other.displayName,
                        username: other.username,
                        color: HeadToHeadArena.otherColor,
                        align: CrossAxisAlignment.end,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                EntranceFadeSlide(
                  delay: const Duration(milliseconds: 1900),
                  offset: const Offset(0, 8),
                  child: DecoratedBox(
                    key: const ValueKey('head-to-head-verdict'),
                    decoration: BoxDecoration(
                      color: verdictColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Text(
                        summary.draws == 0
                            ? verdict
                            : '$verdict · ${summary.draws} '
                                  '${summary.draws == 1 ? 'empate' : 'empates'}',
                        textAlign: TextAlign.center,
                        style: textTheme.labelLarge?.copyWith(
                          color: verdictColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _person(
    BuildContext context, {
    required String name,
    required String username,
    required Color color,
    required CrossAxisAlignment align,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          '@$username',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: AppPalette.textMuted),
        ),
      ],
    );
  }
}

/// Llamada a la acción: la ruta más fácil para darle la vuelta al marcador.
class _RematchCard extends StatelessWidget {
  const _RematchCard({
    required this.entry,
    required this.otherName,
    required this.onTap,
  });

  final HeadToHeadEntry entry;
  final String otherName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final gap = -entry.differenceMilliseconds;
    final message = gap == 0
        ? 'Estáis empatados: un segundo menos y es tuya'
        : 'Te ${gap == 1000 ? 'falta' : 'faltan'} '
              '${_formatGap(gap)} para ganar a $otherName';
    return Card(
      key: const ValueKey('head-to-head-rematch'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bicimadArcadeYellow.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.sports_score_rounded,
                  color: bicimadArcadeYellow,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu revancha más fácil',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${entry.originStationName} → '
                      '${entry.destinationStationName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      message,
                      style: textTheme.bodySmall?.copyWith(
                        color: bicimadArcadeYellow,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppPalette.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatGap(int milliseconds) {
    final seconds = milliseconds / 1000;
    if (seconds >= 60) return formatDurationSeconds(seconds.round());
    if (milliseconds % 1000 == 0) return '${seconds.round()} s';
    return '${seconds.toStringAsFixed(1).replaceAll('.', ',')} s';
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.summary});

  final HeadToHeadSummary summary;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, height: 1);
    String whole(double value) => value.round().toString();
    return Semantics(
      label: '${summary.wins} ganados, ${summary.losses} perdidos',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CountUpText(
                key: const ValueKey('head-to-head-wins'),
                value: summary.wins.toDouble(),
                format: whole,
                delay: const Duration(milliseconds: 1500),
                duration: const Duration(milliseconds: 700),
                style: style?.copyWith(
                  color: summary.wins >= summary.losses
                      ? AppPalette.text
                      : AppPalette.textMuted,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '–',
                  style: style?.copyWith(color: AppPalette.outlineStrong),
                ),
              ),
              CountUpText(
                key: const ValueKey('head-to-head-losses'),
                value: summary.losses.toDouble(),
                format: whole,
                delay: const Duration(milliseconds: 1500),
                duration: const Duration(milliseconds: 700),
                style: style?.copyWith(
                  color: summary.losses >= summary.wins
                      ? AppPalette.text
                      : AppPalette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeadToHeadFilterBar extends StatelessWidget {
  const _HeadToHeadFilterBar({
    required this.filter,
    required this.summary,
    required this.onChanged,
  });

  final _HeadToHeadFilter filter;
  final HeadToHeadSummary summary;
  final ValueChanged<_HeadToHeadFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = {
      _HeadToHeadFilter.all: 'Todos ${summary.entries.length}',
      _HeadToHeadFilter.wins: 'Ganados ${summary.wins}',
      _HeadToHeadFilter.draws: 'Empates ${summary.draws}',
      _HeadToHeadFilter.losses: 'Perdidos ${summary.losses}',
    };
    // Pastillas desplazables en vez de un control segmentado: caben siempre,
    // aunque los números crezcan o la fuente del sistema sea grande.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final value in _HeadToHeadFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: ValueKey('head-to-head-filter-${value.name}'),
                label: Text(labels[value]!),
                selected: filter == value,
                showCheckmark: false,
                onSelected: (_) => onChanged(value),
                labelStyle: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w700,
                  color: filter == value
                      ? AppPalette.background
                      : AppPalette.text,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeadToHeadEntryCard extends StatelessWidget {
  const _HeadToHeadEntryCard({
    required this.entry,
    required this.current,
    required this.other,
    required this.onTap,
  });

  final HeadToHeadEntry entry;
  final SocialProfile current;
  final SocialProfile other;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final resultColor = switch (entry.result) {
      HeadToHeadResult.win => AppPalette.success,
      HeadToHeadResult.draw => colors.onSurfaceVariant,
      HeadToHeadResult.loss => colors.error,
    };
    final difference = entry.differenceMilliseconds;
    final differenceText = difference == 0
        ? 'Empate'
        : '${difference > 0 ? '+' : '-'}${_formatDifference(difference.abs())}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: resultColor, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RouteStops(
                origin: entry.originStationName,
                destination: entry.destinationStationName,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _timeColumn(
                      context,
                      current,
                      entry.currentDurationMilliseconds,
                    ),
                  ),
                  SizedBox(
                    width: 82,
                    child: Column(
                      children: [
                        Text(
                          differenceText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: resultColor,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          switch (entry.result) {
                            HeadToHeadResult.win => 'VICTORIA',
                            HeadToHeadResult.draw => 'EMPATE',
                            HeadToHeadResult.loss => 'DERROTA',
                          },
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: resultColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _timeColumn(
                      context,
                      other,
                      entry.otherDurationMilliseconds,
                      right: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timeColumn(
    BuildContext context,
    SocialProfile profile,
    int milliseconds, {
    bool right = false,
  }) {
    return Column(
      crossAxisAlignment: right
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!right) ...[
              ProfileAvatar(assetPath: profile.avatarAsset, radius: 14),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 92),
              child: Text(
                right ? profile.displayName : '\u0054\u00FA',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: right ? TextAlign.right : TextAlign.left,
              ),
            ),
            if (right) ...[
              const SizedBox(width: 6),
              ProfileAvatar(assetPath: profile.avatarAsset, radius: 14),
            ],
          ],
        ),
        Padding(
          padding: EdgeInsets.only(left: right ? 0 : 34, right: right ? 34 : 0),
          child: Text(
            formatDurationSeconds((milliseconds / 1000).round()),
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ),
      ],
    );
  }

  String _formatDifference(int milliseconds) {
    final seconds = milliseconds / 1000;
    if (seconds >= 60) {
      return formatDurationSeconds((seconds).round());
    }
    if (milliseconds % 1000 == 0) {
      return '${seconds.round()} s';
    }
    return '${seconds.toStringAsFixed(3)} s';
  }
}

class _RouteStops extends StatelessWidget {
  const _RouteStops({required this.origin, required this.destination});

  final String origin;
  final String destination;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800);
    final arrowColor = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          origin,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 24, top: 1, bottom: 1),
            child: Icon(Icons.keyboard_arrow_down, color: arrowColor, size: 20),
          ),
        ),
        Text(
          destination,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ],
    );
  }
}
