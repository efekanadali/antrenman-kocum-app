// lib/presentation/widgets/rank_chip.dart
//
// Kullanıcının rütbe kimliği. Uygulamada tek kaynak seviye testinin
// `overallRank` değeridir; antrenman sayısından ayrı bir seviye türetilmez.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Arma + rütbe adı hapı. Test yapılmadıysa "Rütbeni Öğren" der ve seviye
/// testini açar; kayıt okunana kadar yalnızca yerini korur.
class RankChip extends ConsumerWidget {
  const RankChip({super.key, this.onTap, this.onHero = false});

  /// Rütbe varken dokununca çalışır (verilmezse hap yalnızca gösterimdir).
  final VoidCallback? onTap;

  /// Obsidyen hero yüzey üzerinde mi?
  final bool onHero;

  static const double _height = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rank = ref.watch(trainingProfileProvider)?.overallRank;
    if (rank == null && !ref.watch(trainingProfileLoadedProvider)) {
      return const SizedBox(height: _height);
    }
    final action = rank == null ? () => showLevelTestSheet(context) : onTap;
    final text = onHero ? AppColors.onHero : AppColors.textHigh;
    final muted = onHero ? AppColors.onHeroMuted : AppColors.textMid;
    // Hero iki temada da koyudur: rütbenin açık tonu okunur.
    final rankColor = rank == null
        ? text
        : onHero
        ? athleteRankGradient(rank).first
        : athleteRankColor(rank);

    return Semantics(
      container: true,
      button: action != null,
      label: rank == null
          ? 'Seviye testini aç'
          : 'Sporcu rütbesi: ${rank.label}',
      onTap: action,
      excludeSemantics: true,
      child: Material(
        color: onHero
            ? AppColors.onHero.withValues(alpha: 0.08)
            : AppColors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: onHero
                ? AppColors.onHero.withValues(alpha: 0.16)
                : AppColors.hairline,
            width: AppSpace.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: action,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (rank == null)
                    Icon(Icons.shield_outlined, size: 18, color: muted)
                  else
                    Entrance(
                      key: ValueKey('rank-chip-${rank.name}'),
                      child: RankBadge(rank: rank, size: 24),
                    ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      rank?.label ?? 'Rütbeni Öğren',
                      key: const ValueKey('rank-chip-label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rank == null
                          ? AppText.body.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: rankColor,
                            )
                          : AppText.metricS.copyWith(
                              fontSize: 17,
                              color: rankColor,
                            ),
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 16, color: muted),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
