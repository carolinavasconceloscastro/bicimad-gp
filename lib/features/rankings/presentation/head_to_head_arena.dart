import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/cyclist_figure.dart';
import '../../../shared/widgets/motion.dart';

/// Quién va por delante en el cara a cara, para coronar al ciclista.
enum ArenaLeader { current, other, none }

/// Escena del cara a cara: dos ciclistas (con el avatar de cada uno como
/// cabeza) entran desde los lados, se embisten haciendo un caballito, chocan
/// con un destello y se quedan frente a frente con el "VS" en medio. Al
/// terminar, el que va ganando se lleva la corona.
///
/// La animación dura menos de tres segundos y no se repite sola (tocar la
/// escena la vuelve a lanzar). Con "reducir movimiento" se muestra
/// directamente la pose final.
class HeadToHeadArena extends StatefulWidget {
  const HeadToHeadArena({
    required this.currentAvatar,
    required this.otherAvatar,
    required this.currentName,
    required this.otherName,
    required this.leader,
    this.height = 212,
    super.key,
  });

  final String currentAvatar;
  final String otherAvatar;
  final String currentName;
  final String otherName;
  final ArenaLeader leader;
  final double height;

  static const currentColor = AppPalette.primary;
  static const otherColor = Color(0xFFFF5C6C);

  @override
  State<HeadToHeadArena> createState() => _HeadToHeadArenaState();
}

class _HeadToHeadArenaState extends State<HeadToHeadArena>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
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

  void _replay() {
    if (reduceMotionOf(context)) return;
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey('head-to-head-arena'),
      label:
          'Duelo entre ${widget.currentName} y ${widget.otherName}. '
          'Toca para repetir la animación.',
      button: true,
      child: GestureDetector(
        onTap: _replay,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) => AnimatedBuilder(
              animation: _controller,
              builder: (context, _) =>
                  _buildScene(constraints.maxWidth, _controller.value),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScene(double width, double t) {
    final riderWidth = math.min(156.0, width * 0.4);
    final riderHeight = riderWidth * 100 / 120;
    final groundY = widget.height - 26;
    final center = width / 2;
    const gap = 44.0;
    final restLeft = center - gap / 2 - riderWidth * 0.92;
    final restRight = center + gap / 2 - riderWidth * 0.08;

    // Coreografía en fases sobre t ∈ [0, 1].
    double phase(double from, double to) =>
        ((t - from) / (to - from)).clamp(0.0, 1.0);
    final enter = Curves.easeOutCubic.transform(phase(0, 0.3));
    final charge = Curves.easeInCubic.transform(phase(0.3, 0.48));
    final recoil = Curves.easeOutBack.transform(phase(0.5, 0.72));
    final settle = Curves.easeInOutCubic.transform(phase(0.72, 1));
    final clash = phase(0.47, 0.75);
    final vsPop = Curves.elasticOut.transform(phase(0.5, 0.9));
    final crownDrop = Curves.bounceOut.transform(phase(0.78, 1));

    // Desplazamiento hacia el centro respecto a la pose de reposo.
    double inward;
    if (t < 0.3) {
      inward = -(restLeft + riderWidth) * (1 - enter) - 18 * enter;
    } else if (t < 0.5) {
      inward = -18 + 40 * charge;
    } else if (t < 0.72) {
      inward = 22 - 30 * recoil;
    } else {
      inward = -8 + 8 * settle;
    }
    // Caballito durante la embestida y pequeño rebote tras el choque.
    final wheelie = t < 0.5
        ? -0.26 * math.sin(math.pi * phase(0.26, 0.5))
        : 0.08 * math.sin(math.pi * phase(0.5, 0.7));
    final shake = t > 0.48 && t < 0.62
        ? math.sin(t * 260) * 3 * (1 - phase(0.48, 0.62))
        : 0.0;
    final pedalTurns = 7 * Curves.easeOutCubic.transform(phase(0, 0.86));
    final speedLines = t < 0.5 ? math.sin(math.pi * phase(0, 0.5)) : 0.0;

    Widget rider({required bool left}) {
      return Transform.rotate(
        angle: left ? wheelie : -wheelie,
        alignment: left
            ? const Alignment(-0.57, 0.48)
            : const Alignment(0.57, 0.48),
        child: CyclistFigure(
          key: ValueKey(left ? 'arena-rider-current' : 'arena-rider-other'),
          pedalTurns: pedalTurns,
          color: left
              ? HeadToHeadArena.currentColor
              : HeadToHeadArena.otherColor,
          avatarAsset: left ? widget.currentAvatar : widget.otherAvatar,
          facingLeft: !left,
          width: riderWidth,
        ),
      );
    }

    final leftX = restLeft + inward + shake;
    final rightX = restRight - inward - shake;
    final riderTop = groundY - riderHeight + 4;
    final headDx = riderWidth * 79 / 120;
    final headTop = riderTop + riderWidth * 11 / 120;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ArenaBackdropPainter(
                groundY: groundY,
                speedLines: speedLines,
                scroll: t,
                flash: clash,
              ),
            ),
          ),
          Positioned(left: leftX, top: riderTop, child: rider(left: true)),
          Positioned(left: rightX, top: riderTop, child: rider(left: false)),
          if (clash > 0 && clash < 1)
            Positioned(
              left: center - 70,
              top: groundY - riderHeight * 0.55 - 70,
              width: 140,
              height: 140,
              child: IgnorePointer(
                child: CustomPaint(painter: _ClashPainter(progress: clash)),
              ),
            ),
          Positioned(
            left: center - 40,
            width: 80,
            top: groundY - riderHeight * 0.62 - 26,
            child: Transform.scale(scale: vsPop, child: const _VsMark()),
          ),
          if (widget.leader != ArenaLeader.none && crownDrop > 0)
            Positioned(
              left:
                  (widget.leader == ArenaLeader.current
                      ? leftX + headDx
                      : rightX + riderWidth - headDx) -
                  14,
              top: headTop - 34 - 40 * (1 - crownDrop),
              child: Opacity(
                opacity: crownDrop.clamp(0.0, 1.0),
                child: const Icon(
                  Icons.emoji_events,
                  key: ValueKey('arena-leader-crown'),
                  color: bicimadArcadeYellow,
                  size: 28,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VsMark extends StatelessWidget {
  const _VsMark();

  @override
  Widget build(BuildContext context) {
    return Text(
      'VS',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 40,
        height: 1,
        fontWeight: FontWeight.w900,
        fontStyle: FontStyle.italic,
        letterSpacing: -2,
        color: Colors.white,
        shadows: [
          const Shadow(color: bicimadArcadeYellow, offset: Offset(3, 3)),
          Shadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 12),
        ],
      ),
    );
  }
}

class _ArenaBackdropPainter extends CustomPainter {
  const _ArenaBackdropPainter({
    required this.groundY,
    required this.speedLines,
    required this.scroll,
    required this.flash,
  });

  final double groundY;
  final double speedLines;
  final double scroll;
  final double flash;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E2747), Color(0xFF0B1424), Color(0xFF080B10)],
        ).createShader(rect),
    );
    // Focos: azul a la izquierda, rojo a la derecha.
    for (final (center, color) in [
      (Offset(size.width * 0.18, size.height * 0.2), const Color(0x553D9BFF)),
      (Offset(size.width * 0.82, size.height * 0.2), const Color(0x44FF5C6C)),
    ]) {
      canvas.drawCircle(
        center,
        size.width * 0.42,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(
                Rect.fromCircle(center: center, radius: size.width * 0.42),
              ),
      );
    }
    // Destello del choque.
    final flashAlpha = flash > 0 && flash < 1
        ? math.sin(math.pi * flash).clamp(0.0, 1.0) * 0.5
        : 0.0;
    if (flashAlpha > 0) {
      final c = Offset(size.width / 2, groundY - 50);
      canvas.drawCircle(
        c,
        size.width * 0.5,
        Paint()
          ..shader = RadialGradient(
            colors: [
              bicimadArcadeYellow.withValues(alpha: flashAlpha),
              bicimadArcadeYellow.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: size.width * 0.5)),
      );
    }
    // Asfalto y línea central discontinua que se desplaza.
    canvas.drawRect(
      Rect.fromLTWH(0, groundY, size.width, size.height - groundY),
      Paint()..color = const Color(0xFF121820),
    );
    canvas.drawLine(
      Offset(0, groundY),
      Offset(size.width, groundY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 1,
    );
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final dashY = groundY + (size.height - groundY) / 2;
    final offset = (scroll * 240) % 36;
    for (var x = -36.0 + offset; x < size.width / 2 - 20; x += 36) {
      canvas.drawLine(Offset(x, dashY), Offset(x + 16, dashY), dash);
      final mx = size.width - x;
      canvas.drawLine(Offset(mx, dashY), Offset(mx - 16, dashY), dash);
    }
    // Líneas de velocidad mientras cargan.
    if (speedLines > 0.01) {
      final line = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2;
      final random = math.Random(7);
      for (var i = 0; i < 7; i++) {
        final y = groundY - 18 - random.nextDouble() * (groundY * 0.6);
        final length = 24 + random.nextDouble() * 40;
        final x = random.nextDouble() * size.width * 0.3;
        line.color = Colors.white.withValues(alpha: 0.22 * speedLines);
        canvas.drawLine(Offset(x, y), Offset(x + length, y), line);
        canvas.drawLine(
          Offset(size.width - x, y + 6),
          Offset(size.width - x - length, y + 6),
          line,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaBackdropPainter oldDelegate) =>
      oldDelegate.speedLines != speedLines ||
      oldDelegate.scroll != scroll ||
      oldDelegate.flash != flash ||
      oldDelegate.groundY != groundY;
}

/// Estrella de chispas que se expande y se desvanece en el choque.
class _ClashPainter extends CustomPainter {
  const _ClashPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    final spark = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    for (var i = 0; i < 10; i++) {
      final angle = i * math.pi / 5 + 0.3;
      final inner = 10 + 34 * eased;
      final outer = inner + 16 * (1 - eased) + 6;
      final dir = Offset(math.cos(angle), math.sin(angle));
      spark.color = (i.isEven ? bicimadArcadeYellow : Colors.white).withValues(
        alpha: fade,
      );
      canvas.drawLine(center + dir * inner, center + dir * outer, spark);
    }
    canvas.drawCircle(
      center,
      8 + 40 * eased,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * fade
        ..color = Colors.white.withValues(alpha: 0.7 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant _ClashPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
