// lib/presentation/widgets/training_level_card.dart
//
// Profil sekmesindeki küçük seviye kartı: güncel derece rozeti, İtiş /
// Çekiş / Core özeti ve "Testi Yenile" (test yoksa "Seviye Testini Yap").

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/services/program_generator_service.dart';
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
          AthleteRankSummary(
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
                const SizedBox(height: AppSpace.lg),
                _NextRankProgress(profile: profile),
                const SizedBox(height: AppSpace.lg),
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

String _metricLabel(TestMetric metric, int remaining) => switch (metric) {
  TestMetric.pushUps => '+$remaining şınav',
  TestMetric.pullUps => '+$remaining barfiks',
  TestMetric.plankSeconds => '+$remaining sn plank',
};

/// Bir sonraki rütbeye kalan ilerlemeyi gösteren sade çubuk.
class _NextRankProgress extends StatelessWidget {
  const _NextRankProgress({required this.profile});

  final UserTrainingProfile profile;

  @override
  Widget build(BuildContext context) {
    final push = profile.pushUpReps;
    final pull = profile.pullUpReps;
    final plank = profile.plankSeconds;
    final current = profile.overallRank;
    final OverallRankProgress? measured =
        push != null && pull != null && plank != null
        ? ProgramGeneratorService.overallProgress(
            pushUps: push,
            pullUps: pull,
            plankSeconds: plank,
          )
        : null;
    final next = current.next;
    final progress = next == null ? 1.0 : (measured?.progress ?? 0.0);
    final focus = measured?.focus;
    final String caption;
    if (next == null) {
      caption = 'En üst rütbedesin.';
    } else if (focus == null) {
      caption = 'İlerlemeni görmek için mini testi yap.';
    } else {
      caption =
          'En hızlı yol: ${_metricLabel(focus, measured!.focusRemaining)}';
    }

    return Column(
      key: const ValueKey('training-level-next-rank'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                next == null ? 'Rütbe zirvesi' : 'Sıradaki rütbe: ${next.label}',
                style: AppText.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '%${(progress * 100).round()}',
              style: AppText.metricS.copyWith(fontSize: 15),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 6,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: AppColors.hairlineStrong),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: athleteRankGradient(next ?? current),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(caption, style: AppText.caption),
      ],
    );
  }
}
