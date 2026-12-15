import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'profile_avatar.dart';

/// Tamaño de diseño del ciclista; todo se dibuja en este lienzo y se escala.
const _designSize = Size(120, 100);

/// Puntos clave del dibujo (en coordenadas de diseño, mirando a la derecha).
abstract final class _Geo {
  static const rearWheel = Offset(26, 74);
  static const frontWheel = Offset(96, 74);
  static const wheelRadius = 19.0;
  static const crank = Offset(55, 74);
  static const crankLength = 8.5;
  static const seat = Offset(46, 42);
  static const headTube = Offset(84, 44);
  static const bar = Offset(88, 33);
  static const hip = Offset(47, 37);
  static const shoulder = Offset(70, 21);
  static const head = Offset(79, 11);
  static const headRadius = 11.0;
  static const thigh = 24.0;
  static const shin = 24.0;
}

/// Ciclista ilustrado con pedaleo animable. Si se da [avatarAsset], la
/// cabeza es el avatar del usuario con un casco del color [color].
class CyclistFigure extends StatelessWidget {
  const CyclistFigure({
    required this.pedalTurns,
    required this.color,
    this.avatarAsset,
    this.facingLeft = false,
    this.width = 120,
    this.wheelSpin = true,
    super.key,
  });

  /// Vueltas de biela (0..n). Mueve piernas y radios de las ruedas.
  final double pedalTurns;
  final Color color;
  final String? avatarAsset;
  final bool facingLeft;
  final double width;
  final bool wheelSpin;

  @override
  Widget build(BuildContext context) {
    final scale = width / _designSize.width;
    final height = _designSize.height * scale;
    final headCenter = Offset(
      facingLeft ? _designSize.width - _Geo.head.dx : _Geo.head.dx,
      _Geo.head.dy,
    );
    final avatarRadius = (_Geo.headRadius + 4) * scale;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: CyclistPainter(
                pedalTurns: pedalTurns,
                color: color,
                facingLeft: facingLeft,
                drawHead: avatarAsset == null,
                wheelSpin: wheelSpin,
              ),
            ),
          ),
          if (avatarAsset case final asset?)
            Positioned(
              left: headCenter.dx * scale - avatarRadius,
              top: headCenter.dy * scale - avatarRadius,
              child: ProfileAvatar(
                assetPath: asset,
                radius: avatarRadius,
                borderColor: color,
                borderWidth: 2.5,
              ),
            ),
        ],
      ),
    );
  }
}

class CyclistPainter extends CustomPainter {
  const CyclistPainter({
    required this.pedalTurns,
    required this.color,
    this.facingLeft = false,
    this.drawHead = true,
    this.wheelSpin = true,
  });

  final double pedalTurns;
  final Color color;
  final bool facingLeft;
  final bool drawHead;
  final bool wheelSpin;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = size.width / _designSize.width;
    if (facingLeft) {
      canvas.translate(size.width, 0);
      canvas.scale(-scale, scale);
    } else {
      canvas.scale(scale);
    }

    const frameColor = Color(0xFFE9EEF4);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final angle = pedalTurns * 2 * math.pi;

    // Ruedas con radios que giran.
    for (final wheel in [_Geo.rearWheel, _Geo.frontWheel]) {
      canvas.drawCircle(
        wheel,
        _Geo.wheelRadius,
        stroke
          ..color = frameColor
          ..strokeWidth = 4,
      );
      final spokes = stroke
        ..color = frameColor.withValues(alpha: 0.35)
        ..strokeWidth = 1.2;
      for (var i = 0; i < 4; i++) {
        final a = (wheelSpin ? angle * 1.6 : 0) + i * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a)) * (_Geo.wheelRadius - 2);
        canvas.drawLine(wheel - d, wheel + d, spokes);
      }
    }

    final pedalNear = _Geo.crank + _polar(angle, _Geo.crankLength);
    final pedalFar = _Geo.crank + _polar(angle + math.pi, _Geo.crankLength);

    // Pierna del fondo (más oscura) por detrás del cuadro.
    _drawLeg(canvas, pedalFar, Color.lerp(color, Colors.black, 0.45)!);

    // Cuadro.
    final frame = stroke
      ..color = color
      ..strokeWidth = 4.2;
    final framePath = Path()
      ..moveTo(_Geo.rearWheel.dx, _Geo.rearWheel.dy)
      ..lineTo(_Geo.crank.dx, _Geo.crank.dy)
      ..lineTo(_Geo.seat.dx, _Geo.seat.dy)
      ..close()
      ..moveTo(_Geo.seat.dx, _Geo.seat.dy)
      ..lineTo(_Geo.headTube.dx, _Geo.headTube.dy)
      ..lineTo(_Geo.crank.dx, _Geo.crank.dy)
      ..moveTo(_Geo.headTube.dx, _Geo.headTube.dy)
      ..lineTo(_Geo.frontWheel.dx, _Geo.frontWheel.dy)
      ..moveTo(_Geo.headTube.dx, _Geo.headTube.dy)
      ..lineTo(_Geo.bar.dx, _Geo.bar.dy)
      ..lineTo(_Geo.bar.dx + 6, _Geo.bar.dy + 1);
    canvas.drawPath(framePath, frame);
    // Sillín.
    canvas.drawLine(
      _Geo.seat + const Offset(-6, -3),
      _Geo.seat + const Offset(5, -3),
      stroke
        ..color = frameColor
        ..strokeWidth = 4,
    );
    // Biela.
    canvas.drawLine(
      pedalNear,
      pedalFar,
      stroke
        ..color = frameColor
        ..strokeWidth = 3,
    );

    // Torso y brazo.
    final body = stroke
      ..color = color
      ..strokeWidth = 9;
    canvas.drawLine(_Geo.hip, _Geo.shoulder, body);
    final elbow =
        Offset.lerp(_Geo.shoulder, _Geo.bar, 0.5)! + const Offset(-1, 6);
    canvas.drawPath(
      Path()
        ..moveTo(_Geo.shoulder.dx, _Geo.shoulder.dy)
        ..lineTo(elbow.dx, elbow.dy)
        ..lineTo(_Geo.bar.dx, _Geo.bar.dy),
      stroke
        ..color = color
        ..strokeWidth = 5.5,
    );

    // Pierna cercana por delante.
    _drawLeg(canvas, pedalNear, color);

    if (drawHead) {
      canvas.drawCircle(_Geo.head, _Geo.headRadius - 2, Paint()..color = color);
      // Visera del casco.
      canvas.drawArc(
        Rect.fromCircle(center: _Geo.head, radius: _Geo.headRadius - 2),
        math.pi * 1.05,
        math.pi * 0.95,
        false,
        stroke
          ..color = frameColor
          ..strokeWidth = 3,
      );
    }
    canvas.restore();
  }

  void _drawLeg(Canvas canvas, Offset pedal, Color legColor) {
    final knee = _knee(_Geo.hip, pedal);
    canvas.drawPath(
      Path()
        ..moveTo(_Geo.hip.dx, _Geo.hip.dy)
        ..lineTo(knee.dx, knee.dy)
        ..lineTo(pedal.dx, pedal.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 6.5
        ..color = legColor,
    );
  }

  /// Rodilla por cinemática inversa de dos segmentos, doblada hacia delante.
  static Offset _knee(Offset hip, Offset foot) {
    final delta = foot - hip;
    final distance = delta.distance.clamp(1.0, _Geo.thigh + _Geo.shin - 0.01);
    final a =
        (_Geo.thigh * _Geo.thigh -
            _Geo.shin * _Geo.shin +
            distance * distance) /
        (2 * distance);
    final h = math.sqrt(math.max(0, _Geo.thigh * _Geo.thigh - a * a));
    final dir = delta / delta.distance;
    final mid = hip + dir * a;
    // Perpendicular hacia delante (x positiva).
    final perp = Offset(-dir.dy, dir.dx);
    final candidate = mid + perp * h;
    final other = mid - perp * h;
    return candidate.dx >= other.dx ? candidate : other;
  }

  static Offset _polar(double angle, double radius) =>
      Offset(math.cos(angle), math.sin(angle)) * radius;

  @override
  bool shouldRepaint(covariant CyclistPainter oldDelegate) =>
      oldDelegate.pedalTurns != pedalTurns ||
      oldDelegate.color != color ||
      oldDelegate.facingLeft != facingLeft ||
      oldDelegate.drawHead != drawHead;
}
