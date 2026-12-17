// lib/presentation/widgets/ui/rank_badge.dart
//
// 6 kademeli sporcu rütbesinin vektörel arması. PNG kullanılmaz; her rütbe
// kendi metal gradyanı ve giderek zenginleşen geometrisiyle CustomPainter
// ile çizilir:
//   Çaylak   sade tek şeritli kalkan
//   Gelişen  çift çerçeveli kalkan + 1 chevron
//   Orta     köşeli kalkan + 2 chevron
//   Yetkin   keskin kalkan + yan kanat çizgileri + 3 chevron
//   İleri    taç / elmas tepelikli kanatlı arma
//   Elit     çift kanatlı, taçlı, altın ışıltılı efsane arma

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Rütbenin arma gradyanı (açık → koyu).
List<Color> athleteRankGradient(AthleteRank rank) =>
    AppColors.rankGradients[rank.index];

/// Rütbe başlığı / satır içi rütbe metni rengi.
Color athleteRankColor(AthleteRank rank) => AppColors.rankText(rank.index);

class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.size = 48});

  final AthleteRank rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = athleteRankGradient(rank);
    return Semantics(
      label: '${rank.label} rütbe arması',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: RankBadgePainter(
            tier: rank.index,
            light: colors[0],
            dark: colors[1],
          ),
        ),
      ),
    );
  }
}

/// Arma çizimi; [tier] 0 (Çaylak) … 5 (Elit).
class RankBadgePainter extends CustomPainter {
  RankBadgePainter({
    required this.tier,
    required this.light,
    required this.dark,
  });

  final int tier;
  final Color light;
  final Color dark;

  static const Color _white = Colors.white;

  bool get _hasWings => tier >= 4;
  bool get _hasWingLines => tier == 3;
  bool get _hasCrest => tier >= 4;

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width, size.height);
    final cx = size.width / 2;
    final oy = (size.height - u) / 2;
    canvas.save();
    canvas.translate(0, oy);

    // Kalkan kutusu.
    final sw = (tier >= 4 ? 0.48 : (tier == 3 ? 0.56 : 0.70)) * u;
    final y0 = (_hasCrest ? 0.24 : 0.10) * u;
    final y1 = 0.94 * u;
    final sh = y1 - y0;
    final l = cx - sw / 2;
    final r = cx + sw / 2;

    if (tier == 5) _paintGlow(canvas, cx, u);

    if (_hasWings) {
      if (tier == 5) {
        _paintWingPair(canvas, cx, l, y0 + 0.10 * sh, sh, u, back: true);
      }
      _paintWingPair(canvas, cx, l, y0, sh, u, back: false);
    }
    if (_hasWingLines) _paintWingLines(canvas, cx, l, y0, sh, u);

    final shield = _shieldPath(l, r, cx, y0, y1, sw, sh);
    final rect = Rect.fromLTRB(l, y0, r, y1);

    // Gövde: metal gradyan + ince koyu kontur.
    canvas.drawPath(
      shield,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, dark],
        ).createShader(rect),
    );
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.025 * u
        ..strokeJoin = StrokeJoin.round
        ..color = dark,
    );

    canvas.save();
    canvas.clipPath(shield);

    // Sol üst parlaklık.
    canvas.drawPath(
      Path()
        ..moveTo(l, y0)
        ..lineTo(cx + 0.05 * sw, y0)
        ..lineTo(l, y0 + 0.62 * sh)
        ..close(),
      Paint()..color = _white.withValues(alpha: 0.16),
    );

    // Çaylak: tek dikey şerit.
    if (tier == 0) {
      canvas.drawRect(
        Rect.fromLTRB(cx - 0.08 * sw, y0, cx + 0.08 * sw, y1),
        Paint()..color = _white.withValues(alpha: 0.38),
      );
    }
    canvas.restore();

    // İç çerçeve (Gelişen ve üstü; Gelişen'de belirgin çift çerçeve).
    if (tier >= 1) {
      final c = Offset(cx, y0 + 0.46 * sh);
      final m = Matrix4.identity()
        ..translateByDouble(c.dx, c.dy, 0, 1)
        ..scaleByDouble(0.80, 0.80, 1, 1)
        ..translateByDouble(-c.dx, -c.dy, 0, 1);
      canvas.drawPath(
        shield.transform(m.storage),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (tier == 1 ? 0.035 : 0.022) * u
          ..strokeJoin = StrokeJoin.round
          ..color = _white.withValues(alpha: tier == 1 ? 0.7 : 0.45),
      );
    }

    // Chevronlar.
    final chevrons = switch (tier) {
      0 => 0,
      1 => 1,
      2 => 2,
      _ => 3,
    };
    if (chevrons > 0) {
      const gap = 0.13;
      final mid = y0 + 0.47 * sh;
      final first = mid - (chevrons - 1) * gap * sh / 2 - 0.06 * sh;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.065 * u
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _white.withValues(alpha: 0.92);
      for (var i = 0; i < chevrons; i++) {
        final y = first + i * gap * sh;
        canvas.drawPath(
          Path()
            ..moveTo(cx - 0.24 * sw, y)
            ..lineTo(cx, y + 0.11 * sh)
            ..lineTo(cx + 0.24 * sw, y),
          paint,
        );
      }
    }

    if (tier == 4) _paintDiamondCrest(canvas, cx, y0, u);
    if (tier == 5) {
      _paintCrown(canvas, cx, y0, u);
      _paintSparkles(canvas, cx, u);
    }

    canvas.restore();
  }

  Path _shieldPath(
    double l,
    double r,
    double cx,
    double y0,
    double y1,
    double sw,
    double sh,
  ) {
    switch (tier) {
      case 0:
      case 1:
        // Yuvarlak omuzlu klasik kalkan.
        return Path()
          ..moveTo(l, y0 + 0.10 * sh)
          ..quadraticBezierTo(l, y0, l + 0.12 * sw, y0)
          ..lineTo(r - 0.12 * sw, y0)
          ..quadraticBezierTo(r, y0, r, y0 + 0.10 * sh)
          ..lineTo(r, y0 + 0.50 * sh)
          ..cubicTo(r, y0 + 0.78 * sh, cx + 0.22 * sw, y0 + 0.92 * sh, cx, y1)
          ..cubicTo(cx - 0.22 * sw, y0 + 0.92 * sh, l, y0 + 0.78 * sh, l,
              y0 + 0.50 * sh)
          ..close();
      case 2:
        // Köşeleri kırılmış (köşeli) kalkan.
        return Path()
          ..moveTo(l + 0.16 * sw, y0)
          ..lineTo(r - 0.16 * sw, y0)
          ..lineTo(r, y0 + 0.13 * sh)
          ..lineTo(r, y0 + 0.56 * sh)
          ..lineTo(cx, y1)
          ..lineTo(l, y0 + 0.56 * sh)
          ..lineTo(l, y0 + 0.13 * sh)
          ..close();
      default:
        // Sivri omuzlu keskin kalkan.
        return Path()
          ..moveTo(l - 0.06 * sw, y0)
          ..lineTo(cx, y0 + 0.07 * sh)
          ..lineTo(r + 0.06 * sw, y0)
          ..lineTo(r, y0 + 0.52 * sh)
          ..quadraticBezierTo(r - 0.04 * sw, y0 + 0.80 * sh, cx, y1)
          ..quadraticBezierTo(l + 0.04 * sw, y0 + 0.80 * sh, l, y0 + 0.52 * sh)
          ..close();
    }
  }

  /// Kalkanın sol kenarına bağlı kanat; sağ taraf aynalanır.
  void _paintWingPair(
    Canvas canvas,
    double cx,
    double l,
    double y0,
    double sh,
    double u, {
    required bool back,
  }) {
    final spread = back ? 0.25 * u : 0.21 * u;
    final wing = Path()
      ..moveTo(l + 0.04 * u, y0 + 0.14 * sh)
      ..quadraticBezierTo(
        l - spread * 0.55,
        y0 - 0.10 * u,
        l - spread,
        y0 + 0.02 * sh,
      )
      ..lineTo(l - spread * 0.78, y0 + 0.20 * sh)
      ..lineTo(l - spread * 0.92, y0 + 0.27 * sh)
      ..lineTo(l - spread * 0.56, y0 + 0.38 * sh)
      ..lineTo(l - spread * 0.66, y0 + 0.46 * sh)
      ..lineTo(l + 0.04 * u, y0 + 0.56 * sh)
      ..close();
    final bounds = wing.getBounds();
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: back
            ? [dark, dark.withValues(alpha: 0.55)]
            : [light, dark],
      ).createShader(bounds);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.018 * u
      ..strokeJoin = StrokeJoin.round
      ..color = back ? dark.withValues(alpha: 0.6) : dark;

    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(2 * cx, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(wing, paint);
      canvas.drawPath(wing, edge);
      if (!back) {
        // Tüy çizgileri.
        final feather = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.014 * u
          ..strokeCap = StrokeCap.round
          ..color = _white.withValues(alpha: 0.5);
        for (var i = 0; i < 3; i++) {
          final t = 0.16 + i * 0.12;
          canvas.drawLine(
            Offset(l - 0.01 * u, y0 + (t + 0.06) * sh),
            Offset(l - spread * (0.62 - i * 0.08), y0 + t * sh),
            feather,
          );
        }
      }
      canvas.restore();
    }
  }

  /// Yetkin: kalkanın iki yanında üç kısa kanat çizgisi.
  void _paintWingLines(
    Canvas canvas,
    double cx,
    double l,
    double y0,
    double sh,
    double u,
  ) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04 * u
      ..strokeCap = StrokeCap.round
      ..color = dark;
    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(2 * cx, 0);
        canvas.scale(-1, 1);
      }
      for (var i = 0; i < 3; i++) {
        final y = y0 + (0.18 + i * 0.14) * sh;
        final len = (0.15 - i * 0.03) * u;
        canvas.drawLine(
          Offset(l - 0.05 * u, y + 0.05 * u),
          Offset(l - 0.05 * u - len, y - 0.02 * u),
          paint,
        );
      }
      canvas.restore();
    }
  }

  void _paintDiamondCrest(Canvas canvas, double cx, double y0, double u) {
    final top = y0 - 0.21 * u;
    final mid = y0 - 0.10 * u;
    final diamond = Path()
      ..moveTo(cx, top)
      ..lineTo(cx + 0.08 * u, mid)
      ..lineTo(cx, y0 + 0.02 * u)
      ..lineTo(cx - 0.08 * u, mid)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_white, light],
        ).createShader(diamond.getBounds()),
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.018 * u
        ..strokeJoin = StrokeJoin.round
        ..color = dark,
    );
    canvas.drawLine(
      Offset(cx - 0.08 * u, mid),
      Offset(cx + 0.08 * u, mid),
      Paint()
        ..strokeWidth = 0.012 * u
        ..color = dark.withValues(alpha: 0.6),
    );
  }

  void _paintCrown(Canvas canvas, double cx, double y0, double u) {
    final base = y0 + 0.01 * u;
    final w = 0.17 * u;
    final crown = Path()
      ..moveTo(cx - w, base)
      ..lineTo(cx - w - 0.02 * u, y0 - 0.15 * u)
      ..lineTo(cx - w * 0.45, y0 - 0.07 * u)
      ..lineTo(cx, y0 - 0.21 * u)
      ..lineTo(cx + w * 0.45, y0 - 0.07 * u)
      ..lineTo(cx + w + 0.02 * u, y0 - 0.15 * u)
      ..lineTo(cx + w, base)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_white, light, dark],
          stops: const [0, 0.45, 1],
        ).createShader(crown.getBounds()),
    );
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.018 * u
        ..strokeJoin = StrokeJoin.round
        ..color = dark,
    );
    final jewel = Paint()..color = _white;
    for (final p in [
      Offset(cx - w - 0.02 * u, y0 - 0.15 * u),
      Offset(cx, y0 - 0.21 * u),
      Offset(cx + w + 0.02 * u, y0 - 0.15 * u),
    ]) {
      canvas.drawCircle(p, 0.025 * u, jewel);
    }
  }

  void _paintGlow(Canvas canvas, double cx, double u) {
    final center = Offset(cx, 0.52 * u);
    canvas.drawCircle(
      center,
      0.5 * u,
      Paint()
        ..shader = RadialGradient(
          colors: [
            light.withValues(alpha: 0.55),
            light.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: 0.5 * u)),
    );
  }

  void _paintSparkles(Canvas canvas, double cx, double u) {
    final paint = Paint()..color = _white.withValues(alpha: 0.95);
    for (final (dx, dy, s) in [
      (-0.40, 0.10, 0.055),
      (0.41, 0.20, 0.045),
      (0.36, 0.86, 0.04),
      (-0.36, 0.80, 0.035),
    ]) {
      final c = Offset(cx + dx * u, dy * u);
      final r = s * u;
      final star = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(star, paint);
      canvas.drawPath(
        star,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.008 * u
          ..color = dark.withValues(alpha: 0.6),
      );
    }
  }

  @override
  bool shouldRepaint(RankBadgePainter old) =>
      old.tier != tier || old.light != light || old.dark != dark;
}
