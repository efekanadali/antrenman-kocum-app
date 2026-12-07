// lib/presentation/widgets/athlete_silhouette.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Vitrin kartlarında kullanılan atletik vektör silüetin duruşu.
enum AthletePose {
  /// Yandan şınav (plank) duruşu: ev / vücut ağırlığı antrenmanı.
  pushUp,

  /// Önden baş üstü barbell itişi: spor salonu antrenmanı.
  overheadPress,
}

/// Kalın, yuvarlak uçlu uzuvlardan oluşan atletik vektör silüet.
///
/// Şekil normalize bir koordinat düzleminde tanımlanır ve verilen alana
/// oranı korunarak sığdırılır; arkada hız çizgileri ve eş merkezli halkalar
/// gibi dekoratif öğeler soluk tonla çizilir.
class AthleteSilhouettePainter extends CustomPainter {
  AthleteSilhouettePainter({
    required this.pose,
    required this.color,
    this.decorColor,
  });

  final AthletePose pose;
  final Color color;

  /// Dekoratif çizgi/halka rengi (varsayılan [color] %10).
  final Color? decorColor;

  /// Pozun normalize tasarım alanı.
  Size get _canvas => switch (pose) {
        AthletePose.pushUp => const Size(200, 120),
        AthletePose.overheadPress => const Size(140, 164),
      };

  @override
  void paint(Canvas canvas, Size size) {
    final decor = decorColor ?? color.withValues(alpha: 0.10);
    _paintDecor(canvas, size, decor);

    final design = _canvas;
    final scale = math.min(size.width / design.width, size.height / design.height);
    final dx = (size.width - design.width * scale) / 2;
    final dy = (size.height - design.height * scale) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    switch (pose) {
      case AthletePose.pushUp:
        _paintPushUp(canvas);
      case AthletePose.overheadPress:
        _paintOverheadPress(canvas);
    }
    canvas.restore();
  }

  Paint _limb(double width, [double alpha = 1]) => Paint()
    ..color = color.withValues(alpha: color.a * alpha)
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  Paint _fill([double alpha = 1]) =>
      Paint()..color = color.withValues(alpha: color.a * alpha);

  void _polyline(Canvas canvas, List<Offset> points, Paint paint) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  void _paintDecor(Canvas canvas, Size size, Color decor) {
    final ring = Paint()
      ..color = decor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final center = Offset(size.width * 0.55, size.height * 0.5);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(center, size.shortestSide * 0.26 * i, ring);
    }
    final speed = Paint()
      ..color = decor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = size.height * (0.22 + i * 0.17);
      final x0 = size.width * (0.02 + (i.isEven ? 0 : 0.08));
      canvas.drawLine(Offset(x0, y), Offset(x0 + size.width * 0.16, y), speed);
    }
  }

  void _paintPushUp(Canvas canvas) {
    // Zemin çizgisi.
    canvas.drawLine(
      const Offset(14, 110),
      const Offset(196, 110),
      _limb(3, 0.35),
    );
    // Arka kol (soluk) → ön kol → gövde → bacak.
    _polyline(
      canvas,
      const [Offset(62, 60), Offset(70, 84), Offset(70, 106)],
      _limb(9, 0.45),
    );
    _polyline(canvas, const [Offset(118, 72), Offset(184, 90)], _limb(13, 0.55));
    _polyline(
      canvas,
      const [Offset(52, 57), Offset(118, 71)],
      _limb(17),
    );
    _polyline(
      canvas,
      const [Offset(118, 71), Offset(176, 86), Offset(186, 106)],
      _limb(12),
    );
    _polyline(
      canvas,
      const [Offset(52, 57), Offset(48, 82), Offset(54, 106)],
      _limb(10),
    );
    // Eller.
    canvas.drawLine(const Offset(48, 107), const Offset(62, 107), _limb(6));
    // Baş.
    canvas.drawCircle(const Offset(33, 47), 11, _fill());
  }

  void _paintOverheadPress(Canvas canvas) {
    // Barbell.
    canvas.drawLine(const Offset(4, 22), const Offset(136, 22), _limb(5));
    final plate = _fill();
    final plateSoft = _fill(0.75);
    for (final x in [12.0, 128.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 22), width: 10, height: 40),
          const Radius.circular(3),
        ),
        plate,
      );
    }
    for (final x in [23.0, 117.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 22), width: 7, height: 28),
          const Radius.circular(2),
        ),
        plateSoft,
      );
    }
    // Kollar: omuzdan dirseğe, dirsekten bara.
    _polyline(
      canvas,
      const [Offset(54, 64), Offset(38, 46), Offset(40, 24)],
      _limb(10),
    );
    _polyline(
      canvas,
      const [Offset(86, 64), Offset(102, 46), Offset(100, 24)],
      _limb(10),
    );
    // Gövde (omuz hattı → bel).
    final torso = Path()
      ..moveTo(50, 60)
      ..quadraticBezierTo(70, 54, 90, 60)
      ..lineTo(82, 104)
      ..lineTo(58, 104)
      ..close();
    canvas.drawPath(torso, _fill());
    canvas.drawPath(torso, _limb(6));
    // Bacaklar: hafif açık atletik duruş.
    _polyline(
      canvas,
      const [Offset(62, 102), Offset(52, 130), Offset(50, 156)],
      _limb(12),
    );
    _polyline(
      canvas,
      const [Offset(78, 102), Offset(88, 130), Offset(90, 156)],
      _limb(12),
    );
    canvas.drawLine(const Offset(42, 158), const Offset(54, 158), _limb(7));
    canvas.drawLine(const Offset(86, 158), const Offset(98, 158), _limb(7));
    // Baş.
    canvas.drawCircle(const Offset(70, 42), 11, _fill());
  }

  @override
  bool shouldRepaint(AthleteSilhouettePainter old) =>
      old.pose != pose || old.color != color || old.decorColor != decorColor;
}
