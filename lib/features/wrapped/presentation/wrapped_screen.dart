import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/utils/duration_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../domain/wrapped_report.dart';
import 'wrapped_texts.dart';

/// Year whose Wrapped is offered on [now]: the running year in December, the
/// year just finished in January, and none the rest of the year.
int? wrappedYearOffered(DateTime now) => switch (now.month) {
  12 => now.year,
  1 => now.year - 1,
  _ => null,
};

/// Full-screen story: tap the right side to go on, the left side to go back.
class WrappedScreen extends ConsumerWidget {
  const WrappedScreen({required this.year, super.key});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(wrappedReportProvider(year));
    final displayName = ref.watch(currentDisplayNameProvider);
    return Scaffold(
      backgroundColor: bicimadSocialBlue,
      body: SafeArea(
        child: AsyncStateView<WrappedReport>(
          value: reportAsync,
          data: (report) => WrappedStory(
            report: report,
            displayName: displayName ?? 'Piloto',
            onClose: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
    );
  }
}

class WrappedStory extends StatefulWidget {
  const WrappedStory({
    required this.report,
    required this.displayName,
    required this.onClose,
    super.key,
  });

  final WrappedReport report;
  final String displayName;
  final VoidCallback onClose;

  @override
  State<WrappedStory> createState() => _WrappedStoryState();
}

class _WrappedStoryState extends State<WrappedStory> {
  final _cardKey = GlobalKey();
  var _index = 0;
  var _sharing = false;

  List<Widget> _slides() {
    final report = widget.report;
    final summary = report.summary;
    if (summary.isEmpty) {
      return [
        _Slide(
          kicker: 'Tu ${summary.year} en BiciMAD',
          title: 'Aún no hay viajes',
          body:
              'Cuando sincronices viajes de ${summary.year} aparecerá aquí '
              'tu resumen del año.',
        ),
      ];
    }
    return [
      _Slide(
        kicker: 'Hola, ${widget.displayName}',
        title: 'Tu ${summary.year} en BiciMAD',
        body: 'Esto es lo que dio de sí tu año sobre dos ruedas.',
      ),
      _Slide(
        kicker: 'Viajes',
        big: '${summary.totalTrips}',
        title: summary.totalTrips == 1 ? 'viaje' : 'viajes',
        body: wrappedRankText(report.ranks[WrappedMetric.trips]),
        footer: '${summary.activeDays} días con bici',
      ),
      _Slide(
        kicker: 'Distancia',
        big: wrappedKm(summary.totalDistanceMeters),
        title: '${wrappedHours(summary.totalDurationSeconds)} pedaleando',
        body: wrappedDistanceComparison(summary.totalDistanceMeters),
        footer: summary.climbedMeters > 0
            ? '${summary.climbedMeters.round()} m de desnivel subidos'
            : null,
      ),
      _WhenSlide(report: report),
      _PlacesSlide(report: report),
      for (final award in report.awards) _AwardSlide(award: award),
      _SummarySlide(
        report: report,
        displayName: widget.displayName,
        cardKey: _cardKey,
        sharing: _sharing,
        onShare: _share,
      ),
    ];
  }

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/bicimad_wrapped_${widget.report.summary.year}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'Mi ${widget.report.summary.year} en BiciMAD',
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo compartir la imagen.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides();
    final index = _index.clamp(0, slides.length - 1);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
          child: Row(
            children: [
              for (var i = 0; i < slides.length; i++)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i <= index ? Colors.white : Colors.white38,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Cerrar',
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final width = context.size?.width ?? 1;
              setState(() {
                if (details.localPosition.dx < width / 3) {
                  _index = (index - 1).clamp(0, slides.length - 1);
                } else {
                  _index = (index + 1).clamp(0, slides.length - 1);
                }
              });
            },
            child: KeyedSubtree(key: ValueKey(index), child: slides[index]),
          ),
        ),
      ],
    );
  }
}

const _onBlue = TextStyle(color: Colors.white);

class _Slide extends StatelessWidget {
  const _Slide({
    required this.kicker,
    required this.title,
    this.big,
    this.body,
    this.footer,
    this.child,
  });

  final String kicker;
  final String? big;
  final String title;
  final String? body;
  final String? footer;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            kicker.toUpperCase(),
            style: theme.labelLarge
                ?.merge(_onBlue)
                .copyWith(color: bicimadArcadeYellow, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          if (big != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                big!,
                style: theme.displayLarge
                    ?.merge(_onBlue)
                    .copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          Text(
            title,
            style: theme.headlineMedium
                ?.merge(_onBlue)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          if (body != null) ...[
            const SizedBox(height: 16),
            Text(body!, style: theme.titleMedium?.merge(_onBlue)),
          ],
          if (child != null) ...[const SizedBox(height: 24), child!],
          if (footer != null) ...[
            const SizedBox(height: 24),
            Text(
              footer!,
              style: theme.bodyLarge
                  ?.merge(_onBlue)
                  .copyWith(color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }
}

class _WhenSlide extends StatelessWidget {
  const _WhenSlide({required this.report});

  final WrappedReport report;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final month = summary.strongestMonth;
    final hour = summary.favoriteHour;
    final weekday = summary.favoriteWeekday;
    final maximum = summary.tripsByMonth.reduce((a, b) => a > b ? a : b);
    return _Slide(
      kicker: 'Cuándo pedaleas',
      title: month == null
          ? 'Tu año'
          : 'Tu mes fuerte: ${wrappedMonthName(month)}',
      body: [
        if (weekday != null) 'Sobre todo los ${wrappedWeekdayName(weekday)}',
        if (hour != null) 'a eso de las ${hour.toString().padLeft(2, '0')}:00',
      ].join(', '),
      footer: summary.longestStreakDays > 1
          ? 'Tu mejor racha: ${summary.longestStreakDays} días seguidos'
          : null,
      child: SizedBox(
        height: 120,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 12; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        height: maximum == 0
                            ? 0
                            : 96 * summary.tripsByMonth[i] / maximum,
                        decoration: BoxDecoration(
                          color: i + 1 == month
                              ? bicimadArcadeYellow
                              : Colors.white70,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        wrappedMonthName(i + 1)[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlacesSlide extends StatelessWidget {
  const _PlacesSlide({required this.report});

  final WrappedReport report;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final station = summary.favoriteStation;
    final route = summary.favoriteRoute;
    final districts = summary.districtCodes.length;
    return _Slide(
      kicker: 'Tus sitios',
      title: station == null ? 'Tus estaciones' : station.name,
      body: [
        if (station != null) 'Tu estación favorita, ${station.count} veces.',
        if (route != null)
          'Tu ruta estrella: ${route.originName} → ${route.destinationName}, '
              '${route.count} veces; tu mejor tiempo, '
              '${formatCompactReadableDurationSeconds(route.bestDurationSeconds)}.',
      ].join('\n\n'),
      footer: [
        '${summary.distinctStations} estaciones distintas',
        if (districts > 0) '$districts ${districts == 1 ? 'zona' : 'zonas'}',
      ].join(' · '),
    );
  }
}

class _AwardSlide extends StatelessWidget {
  const _AwardSlide({required this.award});

  final WrappedAward award;

  @override
  Widget build(BuildContext context) {
    final text = wrappedAwardText(award);
    return _Slide(
      kicker: award.scope == WrappedAwardScope.network
          ? 'Premio de tu red'
          : 'Premio',
      big: text.emoji,
      title: text.title,
      body: text.description,
    );
  }
}

class _SummarySlide extends StatelessWidget {
  const _SummarySlide({
    required this.report,
    required this.displayName,
    required this.cardKey,
    required this.sharing,
    required this.onShare,
  });

  final WrappedReport report;
  final String displayName;
  final GlobalKey cardKey;
  final bool sharing;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final rank = report.ranks[WrappedMetric.trips];
    final rows = <(String, String)>[
      ('Viajes', '${summary.totalTrips}'),
      ('Distancia', wrappedKm(summary.totalDistanceMeters)),
      ('Tiempo', wrappedHours(summary.totalDurationSeconds)),
      if (summary.climbedMeters > 0)
        ('Desnivel', '${summary.climbedMeters.round()} m'),
      if (rank != null) ('En tu red', '${rank.position}º de ${rank.total}'),
    ];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RepaintBoundary(
            key: cardKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'BiciMAD ${summary.year}',
                    style: const TextStyle(
                      color: bicimadSocialBlue,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                  Text(displayName, style: const TextStyle(fontSize: 16)),
                  const SizedBox(height: 16),
                  for (final (label, value) in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(label)),
                          Text(
                            value,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  if (report.awards.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final award in report.awards)
                          Chip(
                            label: Text(
                              '${wrappedAwardText(award).emoji} '
                              '${wrappedAwardText(award).title}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: bicimadArcadeYellow,
              foregroundColor: const Color(0xFF102033),
            ),
            onPressed: sharing ? null : onShare,
            icon: const Icon(Icons.share),
            label: const Text('Compartir'),
          ),
        ],
      ),
    );
  }
}

/// Entry card on the General tab while a Wrapped is offered.
class WrappedBanner extends StatelessWidget {
  const WrappedBanner({required this.year, required this.onTap, super.key});

  final int year;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: bicimadSocialBlue,
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.auto_awesome, color: bicimadArcadeYellow),
        title: Text(
          'Tu $year en BiciMAD',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: const Text(
          'Viajes, premios y tu puesto en tu red',
          style: TextStyle(color: Colors.white70),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white),
      ),
    );
  }
}
