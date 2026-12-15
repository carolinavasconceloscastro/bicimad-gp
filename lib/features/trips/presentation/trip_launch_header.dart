import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/utils/duration_formatters.dart';
import '../../../shared/widgets/checkered_flag_strip.dart';
import '../../../shared/widgets/cyclist_figure.dart';
import '../../../shared/widgets/motion.dart';

/// Cabecera de "salida" al abrir un viaje: semáforo de Gran Premio (tres
/// luces rojas que se encienden y pasan a verde), el ciclista con tu avatar
/// sale disparado hacia la bandera a cuadros y el crono cuenta hasta la
/// duración real del viaje.
///
/// Dura unos 2,6 s, no se repite sola (tocar la cabecera la repite) y con
/// "reducir movimiento" se muestra directamente el resultado.
class TripLaunchHeader extends StatefulWidget {
  const TripLaunchHeader({
    required this.durationSeconds,
    required this.avatarAsset,
    this.personalBestSeconds,
    super.key,
  });

  final int durationSeconds;
  final String avatarAsset;

  /// Mejor tiempo propio en esta ruta (incluido este viaje). Si este viaje
  /// lo iguala, al cruzar la meta se celebra el récord; si no, se dice a
  /// cuánto se ha quedado, para dar un objetivo concreto la próxima vez.
  final int? personalBestSeconds;

  bool get isPersonalBest =>
      personalBestSeconds != null && durationSeconds <= personalBestSeconds!;

  @override
  State<TripLaunchHeader> createState() => _TripLaunchHeaderState();
}

class _TripLaunchHeaderState extends State<TripLaunchHeader>
    with SingleTickerProviderStateMixin {
  // Línea de tiempo en milisegundos: semáforo, carrera y, si hay récord,
  // un último tramo para el confeti.
  static const _lightsMs = 940.0;
  static const _rideEndMs = 2600.0;
  static const _confettiMs = 1300.0;

  late final double _totalMs =
      _rideEndMs + (widget.isPersonalBest ? _confettiMs : 0);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _totalMs.round()),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotionOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finalTime = formatDurationSeconds(widget.durationSeconds);
    return Semantics(
      key: const ValueKey('trip-launch-header'),
      label: 'Duración del viaje: $finalTime',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!reduceMotionOf(context)) _controller.forward(from: 0);
        },
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: AppPalette.brandGradient),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _buildFrame(context, _controller.value),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFrame(BuildContext context, double t) {
    final textTheme = Theme.of(context).textTheme;
    final ms = t * _totalMs;
    final ride = ((ms - _lightsMs) / (_rideEndMs - _lightsMs)).clamp(0.0, 1.0);
    final rideEased = Curves.easeInOutCubic.transform(ride);
    final elapsed = (widget.durationSeconds * rideEased).round();
    final green = ms >= _lightsMs;
    final redCount = green ? 0 : (ms / (_lightsMs / 3)).floor().clamp(0, 3);
    final finished = ride >= 1;
    final confetti = widget.isPersonalBest
        ? ((ms - _rideEndMs) / _confettiMs).clamp(0.0, 1.0)
        : 0.0;
    final best = widget.personalBestSeconds;
    final gap = best == null ? null : widget.durationSeconds - best;

    return SizedBox(
      height: 148,
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: CheckeredFlagStrip(height: 8),
          ),
          Positioned(
            left: 18,
            top: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  green
                      ? (ride >= 1 ? 'TIEMPO FINAL' : '¡SALIDA!')
                      : 'PREPARADOS',
                  style: textTheme.labelMedium?.copyWith(
                    color: green && ride < 1
                        ? bicimadArcadeYellow
                        : Colors.white.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
                Text(
                  formatDurationSeconds(elapsed),
                  key: const ValueKey('trip-launch-time'),
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (finished && gap != null)
            Positioned(
              right: 16,
              top: 60,
              child: _ResultChip(
                isRecord: widget.isPersonalBest,
                gapSeconds: gap,
              ),
            ),
          if (confetti > 0 && confetti < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ConfettiPainter(confetti)),
              ),
            ),
          Positioned(
            right: 16,
            top: 24,
            child: _StartLights(redCount: redCount, green: green),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 50,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                const riderWidth = 58.0;
                const finishWidth = 14.0;
                final startX = 14.0;
                final endX = width - riderWidth - finishWidth - 12;
                final x = startX + (endX - startX) * rideEased;
                // Ligero bamboleo de esfuerzo al pedalear.
                final bob = ride > 0 && ride < 1
                    ? math.sin(ride * math.pi * 14) * 1.2
                    : 0.0;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 6,
                      child: Container(
                        height: 2,
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                    // Estela recorrida.
                    Positioned(
                      left: startX,
                      bottom: 6,
                      width: math.max(0, x - startX + riderWidth * 0.3),
                      child: Container(
                        height: 2,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0x00FFD43B), bicimadArcadeYellow],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 6,
                      width: finishWidth,
                      height: 32,
                      child: const _FinishFlag(),
                    ),
                    Positioned(
                      left: x,
                      bottom: 7 + bob,
                      child: CyclistFigure(
                        pedalTurns: 9 * rideEased,
                        color: Colors.white,
                        avatarAsset: widget.avatarAsset,
                        width: riderWidth,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultChip extends StatelessWidget {
  const _ResultChip({required this.isRecord, required this.gapSeconds});

  final bool isRecord;
  final int gapSeconds;

  @override
  Widget build(BuildContext context) {
    final label = isRecord
        ? '¡Récord personal!'
        : 'A ${formatDurationSeconds(gapSeconds)} de tu récord';
    return EntranceFadeSlide(
      scaleFrom: 0.7,
      offset: Offset.zero,
      duration: const Duration(milliseconds: 420),
      child: DecoratedBox(
        key: ValueKey(isRecord ? 'trip-launch-record' : 'trip-launch-gap'),
        decoration: BoxDecoration(
          color: isRecord
              ? bicimadArcadeYellow
              : Colors.black.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isRecord ? Icons.workspace_premium : Icons.flag_outlined,
                size: 15,
                color: isRecord ? const Color(0xFF503D00) : Colors.white,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: isRecord ? const Color(0xFF503D00) : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confeti que cae una sola vez al batir el récord.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.progress);

  final double progress;

  static const _colors = [
    bicimadArcadeYellow,
    Colors.white,
    AppPalette.success,
    AppPalette.danger,
    Color(0xFF8CC8FF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(42);
    final fade = progress < 0.75 ? 1.0 : (1 - progress) / 0.25;
    for (var i = 0; i < 46; i++) {
      final x0 = size.width * (0.45 + random.nextDouble() * 0.55);
      final vx = (random.nextDouble() - 0.5) * size.width * 0.7;
      final vy = -size.height * (0.6 + random.nextDouble() * 0.7);
      final gravity = size.height * 2.4;
      final t = progress;
      final x = x0 + vx * t;
      final y0 = size.height * (0.35 + random.nextDouble() * 0.4);
      final y = y0 + vy * t + gravity * t * t / 2;
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(
        random.nextDouble() * math.pi + t * 9 * (i.isEven ? 1 : -1),
      );
      canvas.drawRect(const Rect.fromLTWH(-3, -1.5, 6, 3), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _StartLights extends StatelessWidget {
  const _StartLights({required this.redCount, required this.green});

  final int redCount;
  final bool green;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                child: _Lamp(
                  color: green
                      ? AppPalette.success
                      : i < redCount
                      ? AppPalette.danger
                      : Colors.white.withValues(alpha: 0.12),
                  lit: green || i < redCount,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp({required this.color, required this.lit});

  final Color color;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: lit
            ? [BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 10)]
            : null,
      ),
    );
  }
}

class _FinishFlag extends StatelessWidget {
  const _FinishFlag();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _FinishFlagPainter());
  }
}

class _FinishFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pole = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    canvas.drawLine(Offset(1, size.height), const Offset(1, 0), pole);
    const cell = 4.0;
    for (var row = 0; row < 3; row++) {
      for (var column = 0; column < 3; column++) {
        canvas.drawRect(
          Rect.fromLTWH(2 + column * cell, row * cell, cell, cell),
          Paint()..color = (row + column).isEven ? Colors.white : Colors.black,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FinishFlagPainter oldDelegate) => false;
}
