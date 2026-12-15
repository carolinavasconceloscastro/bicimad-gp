import 'dart:io';
import 'dart:math' as math;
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
    this.autoAdvance = const Duration(seconds: 6),
    super.key,
  });

  final WrappedReport report;
  final String displayName;
  final VoidCallback onClose;

  /// Time each screen stays before moving on; null turns auto-advance off.
  final Duration? autoAdvance;

  @override
  State<WrappedStory> createState() => _WrappedStoryState();
}

class _WrappedStoryState extends State<WrappedStory>
    with SingleTickerProviderStateMixin {
  final _cardKey = GlobalKey();
  late final AnimationController _progress;
  var _index = 0;
  var _sharing = false;
  var _slideCount = 1;

  @override
  void initState() {
    super.initState();
    _progress =
        AnimationController(
          vsync: this,
          duration: widget.autoAdvance ?? const Duration(seconds: 6),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _goTo(_index + 1);
        });
    WidgetsBinding.instance.addPostFrameCallback((_) => _restartProgress());
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  bool get _isLast => _index >= _slideCount - 1;

  void _restartProgress() {
    if (!mounted) return;
    if (widget.autoAdvance == null || _isLast) {
      _progress.value = _isLast ? 1 : 0;
      _progress.stop();
      return;
    }
    _progress.forward(from: 0);
  }

  void _goTo(int index) {
    final next = index.clamp(0, _slideCount - 1);
    if (next == _index && next == _slideCount - 1) {
      _restartProgress();
      return;
    }
    setState(() => _index = next);
    _restartProgress();
  }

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
        bigChild: _CountUp(
          end: summary.totalTrips.toDouble(),
          format: (value) => '${value.round()}',
        ),
        title: summary.totalTrips == 1 ? 'viaje' : 'viajes',
        body: wrappedRankText(report.ranks[WrappedMetric.trips]),
        footer: '${summary.activeDays} días con bici',
      ),
      _Slide(
        kicker: 'Distancia',
        bigChild: _CountUp(end: summary.totalDistanceMeters, format: wrappedKm),
        title: 'recorridos',
        body: wrappedDistanceComparison(summary.totalDistanceMeters),
        footer: summary.climbedMeters > 0
            ? '${summary.climbedMeters.round()} m de desnivel subidos'
            : null,
      ),
      _Slide(
        kicker: 'Horas en bici',
        bigChild: _CountUp(
          end: summary.totalDurationSeconds.toDouble(),
          format: (value) => wrappedHours(value.round()),
        ),
        title: 'sobre la bici',
        body: wrappedTimeComparison(summary.totalDurationSeconds),
        footer: [
          if (summary.averageTripSeconds != null)
            'Viaje medio: '
                '${formatCompactReadableDurationSeconds(summary.averageTripSeconds!)}',
          'El más largo: '
              '${formatCompactReadableDurationSeconds(summary.longestTripSeconds)}',
        ].join(' · '),
      ),
      _WhenSlide(report: report),
      _PlacesSlide(report: report),
      if (report.soulmate != null) _SoulmateSlide(soulmate: report.soulmate!),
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
    _slideCount = slides.length;
    final index = _index.clamp(0, slides.length - 1);
    return _Backdrop(
      palette: _palettes[index % _palettes.length],
      child: Column(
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
                        color: Colors.white38,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      alignment: Alignment.centerLeft,
                      child: AnimatedBuilder(
                        animation: _progress,
                        builder: (context, _) => FractionallySizedBox(
                          widthFactor: i < index
                              ? 1
                              : i == index
                              ? _progress.value
                              : 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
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
              // Hold to pause, as in stories.
              onLongPressStart: (_) => _progress.stop(),
              onLongPressEnd: (_) {
                if (!_isLast && widget.autoAdvance != null) _progress.forward();
              },
              onTapUp: (details) {
                final width = context.size?.width ?? 1;
                _goTo(
                  details.localPosition.dx < width / 3 ? index - 1 : index + 1,
                );
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey(index), child: slides[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One background per screen: a base dark enough for white text (≥ 4.5:1)
/// and two glow colours that drift over it.
const _palettes = [
  (bicimadSocialBlue, Color(0xFF3D2BB0), Color(0xFF00457F)),
  (Color(0xFF102033), Color(0xFF0071CD), Color(0xFF8E1F48)),
  (Color(0xFF4A2A8C), Color(0xFFB0206A), Color(0xFF0050A0)),
  (Color(0xFF00695C), Color(0xFF0E7C3A), Color(0xFF102033)),
  (Color(0xFF8E1F48), Color(0xFFC2381E), Color(0xFF4A2A8C)),
];

const _onBlue = TextStyle(color: Colors.white);

class _Slide extends StatelessWidget {
  const _Slide({
    required this.kicker,
    required this.title,
    this.bigChild,
    this.body,
    this.footer,
    this.child,
  });

  final String kicker;
  final Widget? bigChild;
  final String title;
  final String? body;
  final String? footer;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final bigStyle = theme.displayLarge
        ?.merge(_onBlue)
        .copyWith(fontWeight: FontWeight.w800);
    var order = 0;
    Widget reveal(Widget child) => _Reveal(order: order++, child: child);
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          reveal(
            Text(
              kicker.toUpperCase(),
              style: theme.labelLarge
                  ?.merge(_onBlue)
                  .copyWith(color: bicimadArcadeYellow, letterSpacing: 1.2),
            ),
          ),
          const SizedBox(height: 12),
          if (bigChild != null)
            reveal(
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: DefaultTextStyle.merge(
                  style: bigStyle,
                  child: bigChild!,
                ),
              ),
            ),
          reveal(
            Text(
              title,
              style: theme.headlineMedium
                  ?.merge(_onBlue)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 16),
            reveal(Text(body!, style: theme.titleMedium?.merge(_onBlue))),
          ],
          if (child != null) ...[const SizedBox(height: 24), reveal(child!)],
          if (footer != null) ...[
            const SizedBox(height: 24),
            reveal(
              Text(
                footer!,
                style: theme.bodyLarge
                    ?.merge(_onBlue)
                    .copyWith(color: Colors.white70),
              ),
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
                      _Grow(
                        delay: i,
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
      bigChild: _Pop(child: Text(text.emoji)),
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
          _Pop(
            maxTurns: 0,
            child: RepaintBoundary(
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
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

bool _animationsOff(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades and slides a line in, one after another by [order].
class _Reveal extends StatelessWidget {
  const _Reveal({required this.order, required this.child});

  static const _step = 180;
  static const _length = 500;

  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_animationsOff(context)) return child;
    final delay = order * _step;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: delay + _length),
      curve: Interval(delay / (delay + _length), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}

/// Counts a figure up from zero.
class _CountUp extends StatelessWidget {
  const _CountUp({required this.end, required this.format});

  final double end;
  final String Function(double value) format;

  @override
  Widget build(BuildContext context) {
    if (_animationsOff(context)) return Text(format(end));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: end),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutExpo,
      builder: (context, value, _) => Text(format(value)),
    );
  }
}

/// Springs in with a little overshoot and a wobble.
class _Pop extends StatelessWidget {
  const _Pop({required this.child, this.maxTurns = 0.04});

  final Widget child;
  final double maxTurns;

  @override
  Widget build(BuildContext context) {
    if (_animationsOff(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      child: child,
      builder: (context, value, child) => Transform.rotate(
        angle: (1 - value) * maxTurns * 2 * 3.141592653589793,
        child: Transform.scale(
          scale: value.clamp(0.0, 1.3),
          alignment: Alignment.centerLeft,
          child: child,
        ),
      ),
    );
  }
}

/// A month bar that grows from the floor, left to right.
class _Grow extends StatelessWidget {
  const _Grow({
    required this.delay,
    required this.height,
    required this.decoration,
  });

  final int delay;
  final double height;
  final Decoration decoration;

  @override
  Widget build(BuildContext context) {
    if (_animationsOff(context)) {
      return Container(height: height, decoration: decoration);
    }
    final start = 300 + delay * 70;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: height),
      duration: Duration(milliseconds: start + 600),
      curve: Interval(start / (start + 600), 1, curve: Curves.easeOutBack),
      builder: (context, value, _) =>
          Container(height: value < 0 ? 0 : value, decoration: decoration),
    );
  }
}

class _SoulmateSlide extends StatelessWidget {
  const _SoulmateSlide({required this.soulmate});

  final WrappedSoulmate soulmate;

  @override
  Widget build(BuildContext context) {
    return _Slide(
      kicker: 'Tu alma gemela ciclista',
      bigChild: _Pop(
        maxTurns: 0,
        child: CircleAvatar(
          radius: 44,
          backgroundColor: Colors.white,
          backgroundImage: AssetImage(
            'assets/avatar/${soulmate.entry.avatarKey}',
          ),
        ),
      ),
      title: soulmate.entry.displayName,
      body: wrappedSoulmateBody(soulmate),
      footer: '${soulmate.affinityPercent} % de afinidad',
    );
  }
}

/// Spotify-style animated background: soft glows drifting over the base
/// colour and slowly turning outlines. Colours cross-fade between screens.
class _Backdrop extends StatefulWidget {
  const _Backdrop({required this.palette, required this.child});

  final (Color, Color, Color) palette;
  final Widget child;

  @override
  State<_Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<_Backdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationsOff(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (base, glowA, glowB) = widget.palette;
    return TweenAnimationBuilder<_PaletteValue>(
      tween: _PaletteTween(end: _PaletteValue(base, glowA, glowB)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOut,
      builder: (context, colors, child) =>
          CustomPaint(painter: _BackdropPainter(_motion, colors), child: child),
      child: widget.child,
    );
  }
}

class _PaletteValue {
  const _PaletteValue(this.base, this.glowA, this.glowB);

  final Color base;
  final Color glowA;
  final Color glowB;
}

class _PaletteTween extends Tween<_PaletteValue> {
  _PaletteTween({required super.end});

  @override
  _PaletteValue lerp(double t) {
    final from = begin ?? end!;
    return _PaletteValue(
      Color.lerp(from.base, end!.base, t)!,
      Color.lerp(from.glowA, end!.glowA, t)!,
      Color.lerp(from.glowB, end!.glowB, t)!,
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.motion, this.colors) : super(repaint: motion);

  final Animation<double> motion;
  final _PaletteValue colors;

  @override
  void paint(Canvas canvas, Size size) {
    const tau = 6.283185307179586;
    final t = motion.value * tau;
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.base);

    void glow(Color color, Offset center, double radius) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    final w = size.width;
    final h = size.height;
    glow(
      colors.glowA,
      Offset(w * (0.25 + 0.2 * math.sin(t)), h * (0.2 + 0.1 * math.cos(t))),
      w * 0.9,
    );
    glow(
      colors.glowB,
      Offset(
        w * (0.8 + 0.15 * math.cos(t * 2)),
        h * (0.75 + 0.1 * math.sin(t)),
      ),
      w * 0.8,
    );

    // Big turning outlines, the "shapes" of a Wrapped story.
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..color = Colors.white.withValues(alpha: 0.07);
    canvas.save();
    canvas.translate(w * 0.85, h * 0.18);
    canvas.rotate(t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.7, height: w * 0.7),
        Radius.circular(w * 0.18),
      ),
      outline,
    );
    canvas.restore();
    canvas.drawCircle(
      Offset(w * 0.1, h * (0.9 + 0.03 * math.sin(t * 2))),
      w * (0.35 + 0.04 * math.sin(t * 3)),
      outline,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.motion != motion;
}
