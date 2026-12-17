// lib/presentation/widgets/training_level_card.dart
//
// Profil sekmesindeki küçük seviye kartı: güncel derece rozeti, İtiş /
// Çekiş / Core özeti ve "Testi Yenile" (test yoksa "Seviye Testini Yap").

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

String _twoDigits(int v) => v.toString().padLeft(2, '0');

String _formatDate(DateTime d) =>
    '${_twoDigits(d.day)}.${_twoDigits(d.month)}.${d.year}';

class TrainingLevelCard extends ConsumerWidget {
  const TrainingLevelCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(trainingProfileProvider);
    final testedAt = profile?.lastTestedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Antrenman seviyesi',
          padding: const EdgeInsets.only(bottom: AppSpace.md),
          trailing: testedAt == null
              ? null
              : Text(
                  _formatDate(testedAt),
                  style: AppText.caption.copyWith(
                    color: AppColors.textMid,
                    fontFeatures: AppText.tabular,
                  ),
                ),
        ),
        if (profile == null)
          AppSurface(
            key: const ValueKey('training-level-empty'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Seviyeni henüz ölçmedin', style: AppText.cardTitle),
                const SizedBox(height: 4),
                Text(
                  'Şınav, barfiks ve plank ile 1 dakikada derecene bak; '
                  'sana özel haftalık programı oluşturalım.',
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpace.lg),
                GhostButton(
                  key: const ValueKey('training-level-start'),
                  label: 'Seviye Testini Yap',
                  icon: Icons.auto_awesome_outlined,
                  expand: true,
                  onPressed: () => showLevelTestSheet(context),
                ),
              ],
            ),
          )
        else
          TrainingRankSummary(
            key: const ValueKey('training-level-summary'),
            profile: profile,
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${profile.environment.label} · '
                  '${profile.daysPerWeek} gün / hafta · ${profile.goal.label}',
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpace.md),
                GhostButton(
                  key: const ValueKey('training-level-retest'),
                  label: 'Testi Yenile',
                  icon: Icons.refresh_rounded,
                  expand: true,
                  onPressed: () => showLevelTestSheet(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
