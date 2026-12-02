// lib/presentation/widgets/ui/reference_note.dart
//
// Hesaplanan değerlerin popülasyon ortalamalarına dayalı referans
// değerler olduğunu belirten kompakt, ikincil bilgilendirme satırı.

import 'package:flutter/material.dart';

import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Küçük bilgi ikonu + soluk, ince tipografili tek paragraf not.
class ReferenceNote extends StatelessWidget {
  const ReferenceNote(this.text, {super.key, this.padding = EdgeInsets.zero});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppText.caption.copyWith(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
