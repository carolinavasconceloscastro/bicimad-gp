import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'cyclist_figure.dart';
import 'motion.dart';

/// Carretera con un ciclista pedaleando.
///
/// - [loop] `true`: cruza la pantalla una y otra vez (pantalla de espera).
/// - [loop] `false`: entra por la izquierda, frena en el centro y se queda
///   quieto (entrada única, para pantallas que no deben tener animaciones
///   infinitas).
///
/// Con "reducir movimiento" el ciclista aparece quieto en el centro.
class RidingCyclistStrip extends StatefulWidget {
  const RidingCyclistStrip({
    this.loop = false,
    this.height = 64,
    this.color = AppPalette.primary,
    this.delay = Duration.zero,
    super.key,
  });

  final bool loop;
  final double height;
  final Color color;
  final Duration delay;

  @override
  State<RidingCyclistStrip> createState() => _RidingCyclistStripState();
}

class _RidingCyclistStripState extends State<RidingCyclistStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.loop
        ? const Duration(milliseconds: 2600)
        : widget.delay + const Duration(milliseconds: 1500),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotionOf(context)) {
      _controller.value = widget.loop ? 0.5 : 1;
    } else if (widget.loop) {
      _controller.repeat();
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
    final reduce = reduceMotionOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final riderWidth = widget.height * 1.1;
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                double x;
                double pedal;
                if (widget.loop) {
                  x = -riderWidth + (width + riderWidth) * t;
                  pedal = t * 6;
                } else {
                  final total = _controller.duration!.inMicroseconds;
                  final start = widget.delay.inMicroseconds / total;
                  final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
                  final eased = appEntranceCurve.transform(local);
                  x =
                      -riderWidth +
                      (width / 2 - riderWidth / 2 + riderWidth) * eased;
                  pedal = reduce ? 0 : 3.2 * eased;
                }
                if (reduce) x = width / 2 - riderWidth / 2;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 2,
                      child: Container(
                        height: 1.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: 0.28),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: x,
                      bottom: 2,
                      child: CyclistFigure(
                        pedalTurns: pedal,
                        color: widget.color,
                        width: riderWidth,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
