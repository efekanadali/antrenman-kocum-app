// lib/presentation/widgets/ui/tinted_icon_box.dart

import 'package:flutter/material.dart';

import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Pastel renkli ikon kutucuğu: [color] tonunun yumuşak zemini
/// ([AppColors.tint]; açık temada %12, koyu temada %18) üzerinde canlı
/// renkli ikon.
class TintedIconBox extends StatelessWidget {
  const TintedIconBox({
    super.key,
    required this.icon,
    required this.color,
    this.size = 36,
    this.iconSize = 18,
    this.radius = 10,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.tint(color),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}
