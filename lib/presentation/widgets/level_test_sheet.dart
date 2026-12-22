// lib/presentation/widgets/level_test_sheet.dart
//
// Seviye Testi & Akıllı Program Öneri: tek ekranlık alt sayfa. Ortam + gün,
// hedef ve 3 soruluk mini test aynı ekrandadır; "Seviyemi Hesapla" önce kısa
// bir sonuç kartı gösterir, onaylanınca haftalık program Program sekmesine
// (aktif program olarak) kaydedilir.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/domain/data/exercise_training_tags.dart';
import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/services/program_generator_service.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Seviye testini açar. [initialEnvironment] verilirse ortam o seçimle
/// başlar (ör. Hazır Rutinler kartları). Program kaydedildiyse `true` döner
/// ve kısa bir bilgi mesajı gösterilir.
Future<bool> showLevelTestSheet(
  BuildContext context, {
  TrainingEnvironment? initialEnvironment,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => LevelTestSheet(initialEnvironment: initialEnvironment),
  );
  if (saved == true) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Programın oluşturuldu ve Program sekmesine eklendi.'),
      ),
    );
  }
  return saved == true;
}

class LevelTestSheet extends ConsumerStatefulWidget {
  const LevelTestSheet({super.key, this.initialEnvironment});

  /// Ön seçili ortam; kayıtlı profildeki ortamın önüne geçer.
  final TrainingEnvironment? initialEnvironment;

  @override
  ConsumerState<LevelTestSheet> createState() => _LevelTestSheetState();
}

class _LevelTestSheetState extends ConsumerState<LevelTestSheet> {
  TrainingEnvironment _environment = TrainingEnvironment.homeNoEquipment;
  int _days = 3;
  TrainingGoal _goal = TrainingGoal.generalFitness;
  int _pushUps = 10;
  int _pullUps = 2;
  int _plankSeconds = 45;
  bool _selfSelect = false;
  AthleteRank _selfRank = AthleteRank.rookie;

  UserTrainingProfile? _resultProfile;
  CustomProgram? _resultProgram;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final previous = ref.read(trainingProfileProvider);
    if (previous != null) {
      _environment = previous.environment;
      _days = previous.daysPerWeek;
      _goal = previous.goal;
      _pushUps = previous.pushUpReps ?? _pushUps;
      _pullUps = previous.pullUpReps ?? _pullUps;
      _plankSeconds = previous.plankSeconds ?? _plankSeconds;
      _selfSelect = previous.hasSelfSelectedLevel;
      _selfRank = previous.overallRank;
    }
    final initial = widget.initialEnvironment;
    if (initial != null) _environment = initial;
  }

  void _calculate() {
    final now = DateTime.now();
    final UserTrainingProfile profile;
    if (_selfSelect) {
      profile = UserTrainingProfile(
        environment: _environment,
        daysPerWeek: _days,
        goal: _goal,
        pushLevel: _selfRank,
        pullLevel: _selfRank,
        coreLegsLevel: _selfRank,
        overallRank: _selfRank,
        lastTestedAt: now,
      );
    } else {
      final result = ProgramGeneratorService.assess(
        pushUps: _pushUps,
        pullUps: _pullUps,
        plankSeconds: _plankSeconds,
      );
      profile = UserTrainingProfile(
        environment: _environment,
        daysPerWeek: _days,
        goal: _goal,
        pushLevel: result.push,
        pullLevel: result.pull,
        coreLegsLevel: result.coreLegs,
        overallRank: result.overall,
        lastTestedAt: now,
        pushUpReps: _pushUps,
        pullUpReps: _pullUps,
        plankSeconds: _plankSeconds,
      );
    }
    final program = ref.read(programGeneratorProvider).generate(profile, now: now);
    setState(() {
      _resultProfile = profile;
      _resultProgram = program;
    });
  }

  Future<void> _save() async {
    final profile = _resultProfile;
    final program = _resultProgram;
    if (profile == null || program == null || _saving) return;
    setState(() => _saving = true);
    await ref.read(trainingProfileProvider.notifier).save(profile);
    // Profil sekmesinden açıldığında program listesi henüz yüklenmemiş
    // olabilir; yerel kayıt okunmadan eklemek mevcut programların üzerine
    // yazar. Önce yüklemenin bitmesi beklenir.
    try {
      await ref.read(customProgramProvider.future);
    } catch (_) {
      // Okuma hatası: notifier mevcut durumla devam eder.
    }
    await ref.read(customProgramProvider.notifier).addProgram(program);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final profile = _resultProfile;
    final program = _resultProgram;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.md,
        AppSpace.page,
        AppSpace.xl + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          if (profile != null && program != null)
            ..._buildResult(profile, program)
          else
            ..._buildForm(),
        ],
      ),
    );
  }

  // ── Form ──────────────────────────────────────────────────────────────────

  List<Widget> _buildForm() {
    return [
      Text('Seviye Testi', style: AppText.pageTitle.copyWith(fontSize: 28)),
      const SizedBox(height: 2),
      Text(
        'Üç kısa adım; sana uygun haftalık programı biz kuralım.',
        style: AppText.caption,
      ),
      const SizedBox(height: AppSpace.xl),
      const SectionHeader(
        'Ortam',
        padding: EdgeInsets.only(bottom: AppSpace.sm),
      ),
      Row(
        children: [
          for (final env in TrainingEnvironment.values) ...[
            if (env.index > 0) const SizedBox(width: 6),
            Expanded(
              child: _Pill(
                key: ValueKey('level-env-${env.name}'),
                label: env.shortLabel,
                selected: _environment == env,
                onTap: () => setState(() => _environment = env),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpace.lg),
      const SectionHeader(
        'Haftalık gün',
        padding: EdgeInsets.only(bottom: AppSpace.sm),
      ),
      Row(
        children: [
          for (final d in kTrainingDaysOptions) ...[
            if (d != kTrainingDaysOptions.first) const SizedBox(width: 6),
            Expanded(
              child: _Pill(
                key: ValueKey('level-days-$d'),
                label: '$d gün',
                selected: _days == d,
                onTap: () => setState(() => _days = d),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpace.xl),
      const SectionHeader(
        'Ana hedef',
        padding: EdgeInsets.only(bottom: AppSpace.sm),
      ),
      Row(
        children: [
          for (final goal in TrainingGoal.values) ...[
            if (goal.index > 0) const SizedBox(width: AppSpace.sm),
            Expanded(
              child: _GoalCard(
                key: ValueKey('level-goal-${goal.name}'),
                goal: goal,
                selected: _goal == goal,
                onTap: () => setState(() => _goal = goal),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: AppSpace.xl),
      SectionHeader(
        _selfSelect ? 'Seviyen' : 'Mini test',
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        trailing: TextButton(
          key: const ValueKey('level-self-select-toggle'),
          onPressed: () => setState(() => _selfSelect = !_selfSelect),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textMid,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            _selfSelect ? 'Teste dön' : 'Seviyemi kendim seçeyim',
            style: AppText.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textMid,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.textMuted,
            ),
          ),
        ),
      ),
      if (_selfSelect) ...[
        // 6 rütbe: 3 + 3 iki satır (dar ekranda kesilmeden).
        for (final row in const [
          [AthleteRank.rookie, AthleteRank.rising, AthleteRank.intermediate],
          [AthleteRank.proficient, AthleteRank.advanced, AthleteRank.elite],
        ]) ...[
          if (row.first != AthleteRank.rookie) const SizedBox(height: 6),
          Row(
            children: [
              for (final rank in row) ...[
                if (rank != row.first) const SizedBox(width: 6),
                Expanded(
                  child: _Pill(
                    key: ValueKey('level-rank-${rank.name}'),
                    label: rank.label,
                    leading: RankBadge(rank: rank, size: 18),
                    selected: _selfRank == rank,
                    onTap: () => setState(() => _selfRank = rank),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: AppSpace.sm),
        Text(
          'İtiş, çekiş ve core için aynı seviye kullanılır.',
          style: AppText.caption,
        ),
      ] else ...[
        _TestInput(
          id: 'push',
          label: 'Şınav',
          hint: 'Tek sette nizami tekrar',
          unit: 'tekrar',
          value: _pushUps,
          max: 60,
          step: 1,
          rank: ProgramGeneratorService.rankFromPushUps(_pushUps),
          onChanged: (v) => setState(() => _pushUps = v),
        ),
        const Hairline(),
        _TestInput(
          id: 'pull',
          label: 'Barfiks',
          hint: 'Tek sette nizami tekrar (0 olabilir)',
          unit: 'tekrar',
          value: _pullUps,
          max: 30,
          step: 1,
          rank: ProgramGeneratorService.rankFromPullUps(_pullUps),
          onChanged: (v) => setState(() => _pullUps = v),
        ),
        const Hairline(),
        _TestInput(
          id: 'plank',
          label: 'Plank',
          hint: 'Formu bozmadan tutuş',
          unit: 'sn',
          value: _plankSeconds,
          max: 240,
          step: 5,
          rank: ProgramGeneratorService.rankFromPlank(_plankSeconds),
          onChanged: (v) => setState(() => _plankSeconds = v),
        ),
      ],
      const SizedBox(height: AppSpace.xl),
      PrimaryButton(
        key: const ValueKey('level-calculate'),
        label: 'Seviyemi Hesapla & Programı Oluştur',
        onPressed: _calculate,
      ),
    ];
  }

  // ── Sonuç ─────────────────────────────────────────────────────────────────

  List<Widget> _buildResult(UserTrainingProfile profile, CustomProgram program) {
    final weak = ProgramGeneratorService.weakPatternsOf(
      profile.pushLevel,
      profile.pullLevel,
      profile.coreLegsLevel,
    );
    final weakLabels = [
      if (weak.contains(MovementPattern.push)) 'İtiş',
      if (weak.contains(MovementPattern.pull)) 'Çekiş',
      if (weak.contains(MovementPattern.core)) 'Core & Bacak',
    ];
    return [
      Text(
        '${ref.watch(currentUserFirstNameProvider)}, sonucun',
        key: const ValueKey('level-result-title'),
        style: AppText.pageTitle.copyWith(fontSize: 28),
      ),
      const SizedBox(height: AppSpace.lg),
      AthleteRankSummary(
        key: const ValueKey('level-result-card'),
        profile: profile,
      ),
      if (weakLabels.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        Text(
          'Denge önceliği: ${weakLabels.join(', ')}. Programa bu bölge için '
          'ekstra hareket eklendi.',
          style: AppText.caption.copyWith(color: AppColors.textMid),
        ),
      ],
      const SizedBox(height: AppSpace.xl),
      SectionHeader(
        'Önerilen program',
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        trailing: Text(
          '${program.days.length} gün · ${program.totalExercises} hareket',
          style: AppText.caption.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textMid,
          ),
        ),
      ),
      Text(program.name, style: AppText.cardTitle),
      const SizedBox(height: AppSpace.sm),
      for (final day in program.days)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 104,
                child: Text(
                  day.name,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Expanded(
                child: Text(
                  day.exercises.map((e) => e.exerciseName).join(', '),
                  style: AppText.caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: AppSpace.xl),
      PrimaryButton(
        key: const ValueKey('level-save-program'),
        label: _saving ? 'Kaydediliyor…' : 'Programı Kaydet',
        icon: Icons.check_rounded,
        onPressed: _saving ? null : _save,
      ),
      const SizedBox(height: AppSpace.sm),
      GhostButton(
        key: const ValueKey('level-back'),
        label: 'Geri dön',
        expand: true,
        onPressed: _saving
            ? null
            : () => setState(() {
                _resultProfile = null;
                _resultProgram = null;
              }),
      ),
    ];
  }
}

/// Rütbe arması + İtiş / Çekiş / Core özeti (sonuç kartı ve Profil kartı).
class AthleteRankSummary extends StatelessWidget {
  const AthleteRankSummary({
    super.key,
    required this.profile,
    this.showBorder = true,
    this.footer,
  });

  final UserTrainingProfile profile;
  final bool showBorder;

  /// Kartın altına eklenen öğe (ör. Profil'deki "Testi Yenile").
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final rank = profile.overallRank;
    return AppSurface(
      showBorder: showBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Entrance(
                key: ValueKey('training-rank-entrance-${rank.name}'),
                child: RankBadge(
                  key: const ValueKey('training-rank-badge'),
                  rank: rank,
                  size: 84,
                ),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(trUpper('Sporcu rütbesi'), style: AppText.sectionLabel),
                    const SizedBox(height: 2),
                    Text(
                      rank.label,
                      key: const ValueKey('training-rank-label'),
                      style: AppText.metricL.copyWith(
                        color: athleteRankColor(rank),
                      ),
                    ),
                    Text(
                      '${rank.index + 1}. kademe / ${AthleteRank.values.length}',
                      style: AppText.caption.copyWith(
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          const Hairline(),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: _RegionRank(label: 'İtiş', rank: profile.pushLevel),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: _RegionRank(label: 'Çekiş', rank: profile.pullLevel),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: _RegionRank(label: 'Plank', rank: profile.coreLegsLevel),
              ),
            ],
          ),
          if (footer != null) ...[
            const SizedBox(height: AppSpace.lg),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _RegionRank extends StatelessWidget {
  const _RegionRank({required this.label, required this.rank});

  final String label;
  final AthleteRank rank;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.caption),
        const SizedBox(height: 4),
        Row(
          children: [
            RankBadge(rank: rank, size: 22),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                rank.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.metricS.copyWith(color: athleteRankColor(rank)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SegmentedBar(
          value: (rank.index + 1) / AthleteRank.values.length,
          segments: AthleteRank.values.length,
          color: athleteRankColor(rank),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
  });

  final String label;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(999);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.accent : AppColors.surface,
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.hairlineStrong,
                width: AppSpace.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 6)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.button.copyWith(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.onAccent : AppColors.textHigh,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    super.key,
    required this.goal,
    required this.selected,
    required this.onTap,
  });

  final TrainingGoal goal;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (goal) {
    TrainingGoal.hypertrophy => Icons.fitness_center_outlined,
    TrainingGoal.strengthSkill => Icons.bolt_outlined,
    TrainingGoal.generalFitness => Icons.directions_run_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.textHigh;
    final muted = selected ? AppColors.onAccent : AppColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.accent : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(
            color: selected ? AppColors.accent : AppColors.hairline,
            width: AppSpace.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_icon, size: 18, color: muted),
                const SizedBox(height: AppSpace.sm),
                Text(
                  goal.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  goal.hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(fontSize: 11, color: muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mini test satırı: etiket + canlı derece, artır / azalt ve ince slider.
class _TestInput extends StatelessWidget {
  const _TestInput({
    required this.id,
    required this.label,
    required this.hint,
    required this.unit,
    required this.value,
    required this.max,
    required this.step,
    required this.rank,
    required this.onChanged,
  });

  /// Test anahtarlarının öneki (`level-test-<id>-plus`).
  final String id;
  final String label;
  final String hint;
  final String unit;
  final int value;
  final int max;
  final int step;
  final AthleteRank rank;
  final ValueChanged<int> onChanged;

  void _set(int next) {
    final clamped = next.clamp(0, max);
    if (clamped == value) return;
    AppHaptics.step();
    onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: ValueKey('level-test-$id'),
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          label,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Rütbe değiştikçe arma ve metin o rütbenin rengine
                        // döner.
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: RankBadge(
                            key: ValueKey('level-test-$id-badge-${rank.name}'),
                            rank: rank,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            rank.label,
                            key: ValueKey('level-test-$id-rank'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: athleteRankColor(rank),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(hint, style: AppText.caption.copyWith(fontSize: 11)),
                  ],
                ),
              ),
              _StepIcon(
                key: ValueKey('level-test-$id-minus'),
                icon: Icons.remove_rounded,
                label: '$label azalt',
                onTap: value <= 0 ? null : () => _set(value - step),
              ),
              SizedBox(
                width: 64,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$value', style: AppText.metricS),
                      TextSpan(text: ' $unit', style: AppText.unit),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              _StepIcon(
                key: ValueKey('level-test-$id-plus'),
                icon: Icons.add_rounded,
                label: '$label artır',
                onTap: value >= max ? null : () => _set(value + step),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: AppColors.accent,
              inactiveTrackColor: AppColors.hairlineStrong,
              thumbColor: AppColors.accent,
              overlayColor: AppColors.accent.withValues(alpha: 0.12),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: SizedBox(
              height: 28,
              child: Slider(
                value: value.clamp(0, max).toDouble(),
                max: max.toDouble(),
                divisions: max ~/ step,
                semanticFormatterCallback: (v) => '${v.round()} $unit',
                onChanged: (v) => _set(v.round()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.hairlineStrong,
              width: AppSpace.hairline,
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: onTap == null ? AppColors.textMuted : AppColors.textMid,
          ),
        ),
      ),
    );
  }
}
