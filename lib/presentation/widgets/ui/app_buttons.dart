// lib/presentation/widgets/ui/app_buttons.dart

import 'package:flutter/material.dart';

import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Ana aksiyon butonu. Atletik yeşil (accent) yalnızca burada dolgu olarak
/// kullanılır; üzerindeki metin koyu obsidyendir (onAccent).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = _ButtonContent(
      label: label,
      icon: icon,
      iconSize: 18,
      gap: AppSpace.sm,
      style: AppText.button,
    );
    return SizedBox(
      width: expand ? double.infinity : null,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          disabledBackgroundColor: AppColors.surfaceRaised,
          disabledForegroundColor: AppColors.textMuted,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// İkincil buton: saydam zemin + hairline kenar, nötr metin.
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.height = 44,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: expand ? double.infinity : null,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: foregroundColor ?? AppColors.textHigh,
          // Yan yana iki buton dar ekranda sığsın diye iç boşluk dengeli.
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          side: BorderSide(
            color: AppColors.hairlineStrong,
            width: AppSpace.hairline,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
        ),
        child: _ButtonContent(
          label: label,
          icon: icon,
          iconSize: 16,
          gap: 6,
          style: AppText.button.copyWith(fontSize: 14),
        ),
      ),
    );
  }
}

/// İkon + etiket. Dar alanlarda (ör. yan yana iki buton, küçük ekran)
/// içerik taşmak yerine orantılı olarak küçülür; etiket tek satırdır.
class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.gap,
    required this.style,
  });

  final String label;
  final IconData? icon;
  final double iconSize;
  final double gap;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: iconSize),
            SizedBox(width: gap),
          ],
          Text(label, style: style, maxLines: 1, softWrap: false),
        ],
      ),
    );
  }
}
