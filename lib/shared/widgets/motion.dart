import 'package:flutter/material.dart';

/// Si el sistema pide reducir el movimiento (accesibilidad), las animaciones
/// decorativas se saltan y se muestra directamente su estado final.
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Curva de entrada "premium": arranca rápido y se posa suave.
const Curve appEntranceCurve = Cubic(0.16, 1, 0.3, 1);

/// Aparición con fundido y desplazamiento corto. Es finita (no deja
/// animaciones en bucle) y respeta la reducción de movimiento.
///
/// [delay] escalona varias apariciones seguidas sin usar temporizadores: la
/// espera forma parte de la propia animación.
class EntranceFadeSlide extends StatefulWidget {
  const EntranceFadeSlide({
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offset = const Offset(0, 18),
    this.scaleFrom = 1,
    super.key,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;
  final double scaleFrom;

  @override
  State<EntranceFadeSlide> createState() => _EntranceFadeSlideState();
}

class _EntranceFadeSlideState extends State<EntranceFadeSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          (widget.delay + widget.duration).inMicroseconds.clamp(1, 1 << 62),
      1,
      curve: appEntranceCurve,
    ),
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
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (context, child) {
        final t = _progress.value;
        final scale = widget.scaleFrom + (1 - widget.scaleFrom) * t;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: widget.offset * (1 - t),
            child: scale == 1
                ? child
                : Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

/// Número que cuenta desde cero hasta [value] al aparecer.
class CountUpText extends StatelessWidget {
  const CountUpText({
    required this.value,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 1100),
    this.delay = Duration.zero,
    this.textAlign,
    super.key,
  });

  final double value;
  final String Function(double value) format;
  final TextStyle? style;
  final Duration duration;
  final Duration delay;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final finalText = format(value);
    if (reduceMotionOf(context)) {
      return Text(finalText, style: style, textAlign: textAlign);
    }
    final total = delay + duration;
    final start = delay.inMicroseconds / total.inMicroseconds.clamp(1, 1 << 62);
    return Semantics(
      label: finalText,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: total,
          builder: (context, t, _) {
            final local = start >= 1
                ? t
                : ((t - start) / (1 - start)).clamp(0.0, 1.0);
            final eased = Curves.easeOutCubic.transform(local);
            return Text(
              eased >= 1 ? finalText : format(value * eased),
              style: style,
              textAlign: textAlign,
            );
          },
        ),
      ),
    );
  }
}
