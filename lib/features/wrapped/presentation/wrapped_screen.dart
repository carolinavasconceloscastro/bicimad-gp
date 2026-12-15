import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/utils/duration_formatters.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../domain/wrapped_extras.dart';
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
    final avatar = ref.watch(selectedAvatarProvider).valueOrNull;
    return Scaffold(
      backgroundColor: bicimadSocialBlue,
      body: SafeArea(
        child: AsyncStateView<WrappedReport>(
          value: reportAsync,
          data: (report) => WrappedStory(
            report: report,
            displayName: displayName ?? 'Piloto',
            avatarAsset: avatar ?? 'assets/avatar/1.png',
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
    this.avatarAsset = 'assets/avatar/1.png',
    this.autoAdvance = const Duration(seconds: 6),
    super.key,
  });

  final WrappedReport report;
  final String displayName;
  final VoidCallback onClose;
  final String avatarAsset;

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

  /// The quiz waits for an answer before the story moves on by itself.
  int? _quizIndex;
  int? _quizAnswer;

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
    final waitsForQuiz = _index == _quizIndex && _quizAnswer == null;
    if (widget.autoAdvance == null || _isLast || waitsForQuiz) {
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
    final quiz = wrappedQuizOptions(summary.totalTrips);
    final podium = report.hasNetwork
        ? wrappedPodium(
            summary: summary,
            network: report.network,
            displayName: widget.displayName,
            avatarKey: widget.avatarAsset,
          )
        : const <WrappedPodiumEntry>[];
    final archetype = WrappedArchetype.of(summary);
    final challenge = WrappedChallenge.closest(summary, report.awards);
    _quizIndex = quiz == null ? null : 1;
    return [
      _Slide(
        kicker: 'Hola, ${widget.displayName}',
        title: 'Tu ${summary.year} en BiciMAD',
        body: 'Esto es lo que dio de sí tu año sobre dos ruedas.',
        footer: 'Toca a la derecha para avanzar · mantén pulsado para pausar',
      ),
      if (quiz != null)
        _QuizSlide(
          options: quiz,
          correct: summary.totalTrips,
          answer: _quizAnswer,
          onAnswer: (value) {
            setState(() => _quizAnswer = value);
            if (value == summary.totalTrips && !_animationsOff(context)) {
              HapticFeedback.mediumImpact();
            }
            _restartProgress();
          },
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
        child: podium.length >= 3 ? _Podium(entries: podium) : null,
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
      if (archetype != null)
        _Slide(
          kicker: 'Tu perfil ciclista',
          bigChild: const _Pop(child: Text('🚴')),
          title: wrappedArchetypeTitle(archetype),
          body: wrappedArchetypeBody(archetype),
        ),
      if (report.soulmate != null) _SoulmateSlide(soulmate: report.soulmate!),
      for (final award in report.awards) _AwardSlide(award: award),
      if (challenge != null) _ChallengeSlide(challenge: challenge),
      _SummarySlide(
        report: report,
        displayName: widget.displayName,
        avatarAsset: widget.avatarAsset,
        cardKey: _cardKey,
        sharing: _sharing,
        onShare: _share,
        onReplay: () {
          setState(() => _quizAnswer = null);
          _goTo(0);
        },
        archetype: archetype,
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
      motif: _Motif.values[index % _Motif.values.length],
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
                transitionBuilder: (child, animation) =>
                    _transition(index, child, animation),
                child: Semantics(
                  key: ValueKey(index),
                  container: true,
                  label: 'Pantalla ${index + 1} de ${slides.length}',
                  child: slides[index],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Each screen enters differently, so the story never feels like a template.
Widget _transition(int index, Widget child, Animation<double> animation) {
  final fade = FadeTransition(opacity: animation, child: child);
  return switch (index % 5) {
    0 => ScaleTransition(
      scale: Tween(begin: 0.9, end: 1.0).animate(animation),
      child: fade,
    ),
    1 => SlideTransition(
      position: Tween(
        begin: const Offset(0.35, 0),
        end: Offset.zero,
      ).animate(animation),
      child: fade,
    ),
    2 => SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.25),
        end: Offset.zero,
      ).animate(animation),
      child: fade,
    ),
    3 => RotationTransition(
      turns: Tween(begin: -0.03, end: 0.0).animate(animation),
      child: ScaleTransition(
        scale: Tween(begin: 0.8, end: 1.0).animate(animation),
        child: fade,
      ),
    ),
    _ => ScaleTransition(
      scale: Tween(begin: 1.25, end: 1.0).animate(animation),
      child: fade,
    ),
  };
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
    return _HapticOnShow(
      child: _Slide(
        kicker: award.scope == WrappedAwardScope.network
            ? 'Premio de tu red'
            : 'Premio',
        bigChild: _Pop(child: Text(text.emoji)),
        title: text.title,
        body: text.description,
      ),
    );
  }
}

class _SummarySlide extends StatelessWidget {
  const _SummarySlide({
    required this.report,
    required this.displayName,
    required this.avatarAsset,
    required this.cardKey,
    required this.sharing,
    required this.onShare,
    required this.onReplay,
    required this.archetype,
  });

  final WrappedReport report;
  final String displayName;
  final String avatarAsset;
  final GlobalKey cardKey;
  final bool sharing;
  final VoidCallback onShare;
  final VoidCallback onReplay;
  final WrappedArchetype? archetype;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 350,
                child: _Pop(
                  maxTurns: 0,
                  child: RepaintBoundary(
                    key: cardKey,
                    child: WrappedShareCard(
                      report: report,
                      displayName: displayName,
                      avatarAsset: avatarAsset,
                      archetype: archetype,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: bicimadArcadeYellow,
                  foregroundColor: const Color(0xFF102033),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: sharing ? null : onShare,
                icon: const Icon(Icons.share),
                label: const Text('Compartir'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: onReplay,
                icon: const Icon(Icons.replay),
                label: const Text('Ver otra vez'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The card that is shared as an image: dark, high-contrast, story-shaped.
class WrappedShareCard extends StatelessWidget {
  const WrappedShareCard({
    required this.report,
    required this.displayName,
    required this.avatarAsset,
    required this.archetype,
    super.key,
  });

  static const _ink = Color(0xFF0B1424);
  static const _muted = Color(0xFFB9C3D3);

  final WrappedReport report;
  final String displayName;
  final String avatarAsset;
  final WrappedArchetype? archetype;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final rank = report.ranks[WrappedMetric.trips];
    const label = TextStyle(
      color: bicimadArcadeYellow,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
    );
    Widget stat(String value, String caption) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
          Text(caption, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    );
    Widget ranked(int position, String text) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Text(
              '$position',
              style: const TextStyle(
                color: _muted,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Stack(
        children: [
          // Colour art behind the header, like a cover.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 150,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    bicimadSocialBlue,
                    Color(0xFF4A2A8C),
                    Color(0xFF8E1F48),
                  ],
                ),
              ),
              child: CustomPaint(
                painter: _MotifPainter(
                  const AlwaysStoppedAnimation(0.15),
                  _Motif.wheels,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 110,
            height: 40,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_ink.withValues(alpha: 0), _ink],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: bicimadArcadeYellow,
                        shape: BoxShape.circle,
                      ),
                      child: CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.white,
                        backgroundImage: AssetImage(avatarAsset),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('MI ${summary.year} EN BICIMAD', style: label),
                          const SizedBox(height: 2),
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                if (archetype != null) ...[
                  const Text('MI PERFIL CICLISTA', style: label),
                  const SizedBox(height: 4),
                  Text(
                    wrappedArchetypeTitle(archetype!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                Row(
                  children: [
                    stat('${summary.totalTrips}', 'viajes'),
                    stat(
                      (summary.totalDistanceMeters / 1000).round().toString(),
                      'km',
                    ),
                    stat(
                      (summary.totalDurationSeconds / 3600).round().toString(),
                      'horas',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOP ESTACIONES', style: label),
                          for (final (index, station)
                              in summary.topStations.indexed)
                            ranked(index + 1, station.name),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('MIS PREMIOS', style: label),
                          if (report.awards.isEmpty)
                            ranked(1, 'El año que viene'),
                          for (final (index, award)
                              in report.awards.take(3).indexed)
                            ranked(
                              index + 1,
                              '${wrappedAwardText(award).emoji} '
                              '${wrappedAwardText(award).title}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (rank != null)
                      _CardPill('${rank.position}º de ${rank.total} en mi red'),
                    if (summary.longestStreakDays > 1)
                      _CardPill('Racha de ${summary.longestStreakDays} días'),
                    if (summary.climbedMeters > 0)
                      _CardPill('${summary.climbedMeters.round()} m subidos'),
                  ],
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(
                      Icons.pedal_bike,
                      color: bicimadArcadeYellow,
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'bicimad gp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        '#BiciMADWrapped',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardPill extends StatelessWidget {
  const _CardPill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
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
  const _Backdrop({
    required this.palette,
    required this.motif,
    required this.child,
  });

  final (Color, Color, Color) palette;
  final _Motif motif;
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
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The shapes change with every screen and cross-fade in.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 800),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween(begin: 1.3, end: 1.0).animate(animation),
                child: child,
              ),
            ),
            child: CustomPaint(
              key: ValueKey(widget.motif),
              painter: _MotifPainter(_motion, widget.motif),
              size: Size.infinite,
            ),
          ),
          widget.child,
        ],
      ),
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
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.motion != motion;
}

enum _Motif { frames, ripples, stripes, dots, waves, wheels, zigzag }

/// Big translucent shapes over the glows; a different motif per screen.
class _MotifPainter extends CustomPainter {
  _MotifPainter(this.motion, this.motif) : super(repaint: motion);

  final Animation<double> motion;
  final _Motif motif;

  @override
  void paint(Canvas canvas, Size size) {
    const tau = 6.283185307179586;
    final t = motion.value * tau;
    final w = size.width;
    final h = size.height;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.07);
    final accent = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = bicimadArcadeYellow.withValues(alpha: 0.18);

    switch (motif) {
      case _Motif.frames:
        canvas.save();
        canvas.translate(w * 0.85, h * 0.18);
        canvas.rotate(t);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: w * 0.7,
              height: w * 0.7,
            ),
            Radius.circular(w * 0.18),
          ),
          line,
        );
        canvas.restore();
        canvas.drawCircle(
          Offset(w * 0.1, h * 0.9),
          w * (0.35 + 0.04 * math.sin(t * 3)),
          line,
        );
      case _Motif.ripples:
        for (var i = 0; i < 4; i++) {
          final phase = (motion.value + i / 4) % 1;
          canvas.drawCircle(
            Offset(w * 0.5, h * 1.05),
            w * (0.2 + phase * 1.1),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 14
              ..color = Colors.white.withValues(alpha: 0.1 * (1 - phase)),
          );
        }
      case _Motif.stripes:
        canvas.save();
        canvas.rotate(-0.5);
        final shift = motion.value * 120;
        for (var x = -h; x < w + h; x += 120) {
          canvas.drawLine(
            Offset(x + shift, -h),
            Offset(x + shift, h * 2),
            line..strokeWidth = 34,
          );
        }
        canvas.restore();
      case _Motif.dots:
        for (var row = 0; row < 9; row++) {
          for (var column = 0; column < 6; column++) {
            final twinkle = 0.5 + 0.5 * math.sin(t * 2 + row * 0.9 + column);
            canvas.drawCircle(
              Offset(
                w * (column + 0.5) / 6,
                (h * (row + 0.5) / 9 + motion.value * h / 9) % h,
              ),
              3 + 5 * twinkle,
              Paint()
                ..color = Colors.white.withValues(alpha: 0.05 + 0.1 * twinkle),
            );
          }
        }
      case _Motif.waves:
        for (var i = 0; i < 3; i++) {
          final path = Path();
          final baseY = h * (0.62 + i * 0.12);
          for (var x = 0.0; x <= w; x += 8) {
            final y = baseY + 22 * math.sin(x / w * tau * 1.5 + t + i);
            x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
          }
          canvas.drawPath(path, i == 1 ? accent : line);
        }
      case _Motif.wheels:
        void wheel(Offset center, double radius, double angle) {
          canvas.drawCircle(center, radius, line);
          canvas.drawCircle(center, radius * 0.12, line);
          for (var spoke = 0; spoke < 8; spoke++) {
            final a = angle + spoke * tau / 8;
            canvas.drawLine(
              center,
              center + Offset(math.cos(a), math.sin(a)) * radius,
              Paint()
                ..strokeWidth = 3
                ..color = Colors.white.withValues(alpha: 0.08),
            );
          }
        }
        wheel(Offset(w * 0.05, h * 0.85), w * 0.42, t);
        wheel(Offset(w * 1.0, h * 0.12), w * 0.32, -t * 1.3);
      case _Motif.zigzag:
        canvas.save();
        canvas.translate(0, h * 0.08 + 18 * math.sin(t));
        for (var band = 0; band < 2; band++) {
          final path = Path()..moveTo(-20, band * h * 0.78);
          for (var x = -20.0; x <= w + 40; x += 48) {
            path.lineTo(x + 24, band * h * 0.78 + 36);
            path.lineTo(x + 48, band * h * 0.78);
          }
          canvas.drawPath(path, band == 0 ? accent : line);
        }
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MotifPainter oldDelegate) =>
      oldDelegate.motif != motif || oldDelegate.motion != motion;
}

/// Asks the user to guess before the real number is shown.
class _QuizSlide extends StatelessWidget {
  const _QuizSlide({
    required this.options,
    required this.correct,
    required this.answer,
    required this.onAnswer,
  });

  final List<int> options;
  final int correct;
  final int? answer;
  final ValueChanged<int> onAnswer;

  @override
  Widget build(BuildContext context) {
    final answered = answer != null;
    final right = answer == correct;
    return _Slide(
      kicker: 'Antes de nada',
      title: '¿Cuántos viajes crees que hiciste este año?',
      body: !answered
          ? 'Elige una respuesta.'
          : right
          ? '¡Exacto! Te conoces bien.'
          : 'Casi. Fueron $correct.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _QuizOption(
                value: option,
                state: !answered
                    ? _OptionState.open
                    : option == correct
                    ? _OptionState.right
                    : option == answer
                    ? _OptionState.wrong
                    : _OptionState.muted,
                onPressed: answered ? null : () => onAnswer(option),
              ),
            ),
        ],
      ),
    );
  }
}

enum _OptionState { open, right, wrong, muted }

class _QuizOption extends StatelessWidget {
  const _QuizOption({
    required this.value,
    required this.state,
    required this.onPressed,
  });

  final int value;
  final _OptionState state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (state) {
      _OptionState.open => (Colors.white, const Color(0xFF102033)),
      _OptionState.right => (bicimadArcadeYellow, const Color(0xFF102033)),
      _OptionState.wrong => (Colors.white24, Colors.white),
      _OptionState.muted => (Colors.white12, Colors.white70),
    };
    return AnimatedScale(
      scale: state == _OptionState.right ? 1.05 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background,
          disabledForegroundColor: foreground,
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        onPressed: onPressed,
        child: Text(state == _OptionState.right ? '$value ✓' : '$value'),
      ),
    );
  }
}

/// Top three of the network by journeys, with the user highlighted.
class _Podium extends StatelessWidget {
  const _Podium({required this.entries});

  final List<WrappedPodiumEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (index, entry) in entries.indexed)
          _Reveal(
            order: 4 + index,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: entry.isCurrentUser ? Colors.white24 : Colors.white10,
                borderRadius: BorderRadius.circular(12),
                border: entry.isCurrentUser
                    ? Border.all(color: bicimadArcadeYellow, width: 2)
                    : null,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${entry.position}º',
                      style: const TextStyle(
                        color: bicimadArcadeYellow,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.white,
                    backgroundImage: AssetImage(
                      entry.avatarKey.contains('/')
                          ? entry.avatarKey
                          : 'assets/avatar/${entry.avatarKey}',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.isCurrentUser ? 'Tú' : entry.displayName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.trips}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ChallengeSlide extends StatelessWidget {
  const _ChallengeSlide({required this.challenge});

  final WrappedChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final award = wrappedAwardText(
      WrappedAward(id: challenge.awardId, scope: WrappedAwardScope.personal),
    );
    return _Slide(
      kicker: 'Tu próximo reto',
      bigChild: Opacity(opacity: 0.5, child: Text(award.emoji)),
      title: award.title,
      body: wrappedChallengeText(challenge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: challenge.progress),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: _animationsOff(context) ? challenge.progress : value,
                minHeight: 12,
                color: bicimadArcadeYellow,
                backgroundColor: Colors.white24,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${challenge.current} de ${challenge.target}',
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/// A short vibration when the screen appears (award reveals).
class _HapticOnShow extends StatefulWidget {
  const _HapticOnShow({required this.child});

  final Widget child;

  @override
  State<_HapticOnShow> createState() => _HapticOnShowState();
}

class _HapticOnShowState extends State<_HapticOnShow> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animationsOff(context)) HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
