// lib/presentation/widgets/ui/entrance.dart

import 'package:flutter/material.dart';

/// Başarı ve rütbe armalarının tek seferlik girişi: hafifçe büyüyerek
/// belirir ve durur. Sistemde animasyonlar kapalıysa doğrudan görünür.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 480),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : duration,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: Curves.easeOut.transform(t),
        child: Transform.scale(
          scale: 0.86 + 0.14 * Curves.easeOutBack.transform(t),
          child: child,
        ),
      ),
    );
  }
}
