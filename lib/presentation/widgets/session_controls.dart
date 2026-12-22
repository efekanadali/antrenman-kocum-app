// lib/presentation/widgets/session_controls.dart
//
// Program ve tek hareketlik antrenman ekranlarının ortak parçaları: set
// varken çıkış onayı ve başparmak bölgesindeki dinlenme kontrolleri.

import 'package:flutter/material.dart';

import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Kaydedilmemiş set varken çıkışı onaylatır; "Çık" seçilirse `true`.
Future<bool> confirmSessionExit(BuildContext context) async {
  AppHaptics.warning();
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('session-exit-dialog'),
      backgroundColor: AppColors.surface,
      title: Text(
        'Antrenmandan çıkmak istiyor musun?',
        style: AppText.cardTitle,
      ),
      content: Text(
        'Kaydedilmemiş setlerin silinecek.',
        style: AppText.bodyMuted,
      ),
      actions: [
        TextButton(
          key: const ValueKey('session-exit-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Çık'),
        ),
        FilledButton(
          key: const ValueKey('session-exit-stay'),
          onPressed: () => Navigator.of(context).pop(false),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
          ),
          child: const Text('Devam Et'),
        ),
      ],
    ),
  );
  return leave ?? false;
}

/// Dinlenme sırasında ana butonun hemen üstünde duran üç büyük kontrol:
/// `+15 sn`, `+30 sn`, `Atla`.
class RestControls extends StatelessWidget {
  const RestControls({super.key, required this.onAdd, required this.onSkip});

  final ValueChanged<int> onAdd;
  final VoidCallback onSkip;

  static const double _height = 52;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final seconds in const [15, 30]) ...[
          Expanded(
            child: GhostButton(
              key: ValueKey('rest-add-$seconds'),
              label: '+$seconds sn',
              height: _height,
              expand: true,
              onPressed: () => onAdd(seconds),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
        ],
        Expanded(
          child: GhostButton(
            key: const ValueKey('rest-skip'),
            label: 'Atla',
            icon: Icons.skip_next_outlined,
            height: _height,
            expand: true,
            onPressed: onSkip,
          ),
        ),
      ],
    );
  }
}
