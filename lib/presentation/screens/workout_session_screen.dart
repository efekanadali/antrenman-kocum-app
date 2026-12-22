// lib/presentation/screens/workout_session_screen.dart

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/core/utils/enum_label.dart';
import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart' as mli;
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/workout_summary_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/session_controls.dart';
import 'package:calisthenics_app/presentation/widgets/set_effort_sheet.dart';

class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({super.key, required this.exercise});

  final Exercise exercise;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  static const int _defaultRir = 2;
  static const double _defaultBodyWeightKg = 70.0;

  Timer? _workTimer;
  Timer? _restTimer;
  Duration _workElapsed = Duration.zero;
  Duration _restRemaining = Duration.zero;
  bool _isPaused = false;
  bool _restRunning = false;
  int _restPresetSeconds = 60;
  late int _totalSets;
  int _completedSets = 0;

  /// Özet ekranına bir kez geçilir (çift dokunuş seansı iki kez kaydetmesin).
  bool _finished = false;
  double _lastBodyWeightKg = _defaultBodyWeightKg;
  double _profileBodyWeightKg = _defaultBodyWeightKg;
  double? _lastLoadKg;
  final List<mli.WorkoutSet> _recordedSets = <mli.WorkoutSet>[];

  bool get _isTimed => isTimedExercise(
    exerciseName: widget.exercise.name,
    exerciseId: widget.exercise.id,
  );

  @override
  void initState() {
    super.initState();
    _totalSets = _totalSetsForLevel(widget.exercise.level);
    _loadBodyWeight();
    _startWorkTimer();
  }

  Future<void> _loadBodyWeight() async {
    try {
      final savedWeight = await loadProfileBodyWeightKg();
      if (savedWeight != null && mounted) {
        setState(() {
          _lastBodyWeightKg = savedWeight;
          _profileBodyWeightKg = savedWeight;
        });
      }
    } catch (_) {
      // Varsayılan vücut ağırlığı kullanılır
    }
  }

  @override
  void dispose() {
    _workTimer?.cancel();
    _restTimer?.cancel();
    super.dispose();
  }

  int _totalSetsForLevel(ExerciseLevel level) {
    switch (level) {
      case ExerciseLevel.beginner:
        return 3;
      case ExerciseLevel.intermediate:
        return 4;
      case ExerciseLevel.advanced:
        return 5;
    }
  }

  String _repsForLevel(ExerciseLevel level) {
    if (_isTimed) {
      switch (level) {
        case ExerciseLevel.beginner:
          return '20-30 saniye';
        case ExerciseLevel.intermediate:
          return '30-45 saniye';
        case ExerciseLevel.advanced:
          return '45-60 saniye';
      }
    }
    switch (level) {
      case ExerciseLevel.beginner:
        return '8-10 tekrar';
      case ExerciseLevel.intermediate:
        return '10-12 tekrar';
      case ExerciseLevel.advanced:
        return '6-8 tekrar';
    }
  }

  int _targetValueForLevel(ExerciseLevel level) {
    if (_isTimed) {
      switch (level) {
        case ExerciseLevel.beginner:
          return 30;
        case ExerciseLevel.intermediate:
          return 45;
        case ExerciseLevel.advanced:
          return 60;
      }
    }
    switch (level) {
      case ExerciseLevel.beginner:
        return 10;
      case ExerciseLevel.intermediate:
        return 15;
      case ExerciseLevel.advanced:
        return 8;
    }
  }

  void _startWorkTimer() {
    _workTimer?.cancel();
    _workTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isPaused || _restRunning || !mounted) {
        return;
      }
      setState(() {
        _workElapsed += const Duration(seconds: 1);
      });
    });
  }

  void _startRest() {
    // Dinlenme başladığında çalışma sayacını durdur (dinlenme süresi MLI veya aktif süreye eklenmez).
    _workTimer?.cancel();

    setState(() {
      _restRemaining = Duration(seconds: _restPresetSeconds);
      _restRunning = true;
    });

    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restRemaining.inSeconds <= 1) {
        timer.cancel();
        setState(() {
          _restRemaining = Duration.zero;
          _restRunning = false;
        });
        _startWorkTimer();
        AppHaptics.restFinished();
        return;
      }

      setState(() {
        _restRemaining -= const Duration(seconds: 1);
      });
    });
  }

  void _stopRest() {
    _restTimer?.cancel();
    AppHaptics.step();
    setState(() {
      _restRunning = false;
      _restRemaining = Duration.zero;
    });
    _startWorkTimer();
  }

  void _addRestSeconds(int seconds) {
    if (!_restRunning) return;
    AppHaptics.step();
    setState(() {
      _restRemaining += Duration(seconds: seconds);
    });
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
  }

  /// MLI hesaplamasında kullanılan biyomekanik model (α_BW, Lf, kompartıman).
  late final mli.Exercise _mliExercise =
      ExerciseMliResolver(catalog: <Exercise>[widget.exercise]).build(
        CustomProgramExercise(
          exerciseId: widget.exercise.id,
          exerciseName: widget.exercise.name,
          sets: _totalSets,
          value: _targetValueForLevel(widget.exercise.level),
          isTimed: _isTimed,
        ),
        detail: widget.exercise,
      );

  Future<SetEffortResult?> _askSetEffort({
    required bool isTimed,
    required int defaultTargetValue,
  }) async {
    final initialLoad =
        _lastLoadKg ?? await loadLastLiftedWeightKg(widget.exercise.id);
    if (!mounted) return null;
    // Önceki setin değerleri bu sete taşınır; ilk sette hedef kullanılır.
    final previous = _recordedSets.isEmpty ? null : _recordedSets.last;
    return showSetEffortSheet(
      context: context,
      exercise: _mliExercise,
      isTimed: isTimed,
      targetValue: defaultTargetValue,
      valueEditable: true,
      initialValue: isTimed ? previous?.durationInSeconds : previous?.reps,
      initialExtraWeightKg: previous?.extraWeightKg ?? 0,
      profileBodyWeightKg: _profileBodyWeightKg,
      initialBodyWeightKg: _lastBodyWeightKg,
      initialLoadKg: initialLoad,
      defaultRir: _defaultRir,
    );
  }

  Future<void> _completeSet() async {
    if (_completedSets >= _totalSets) {
      _finishWorkout();
      return;
    }

    final targetValue = _targetValueForLevel(widget.exercise.level);
    final effort = await _askSetEffort(
      isTimed: _isTimed,
      defaultTargetValue: targetValue,
    );
    if (!mounted || effort == null) {
      return;
    }

    final setEntry = effort.toWorkoutSet(isTimed: _isTimed);
    final load = effort.loadKg;
    if (load != null) {
      _lastLoadKg = load;
      unawaited(saveLastLiftedWeightKg(widget.exercise.id, load));
    }

    setState(() {
      _lastBodyWeightKg = effort.bodyWeightKg;
      _recordedSets.add(setEntry);
      _completedSets += 1;
    });

    if (_completedSets < _totalSets) {
      AppHaptics.setCompleted();
      _startRest();
      return;
    }

    _finishWorkout();
  }

  void _openRestSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.0)),
        side: BorderSide(color: AppColors.border, width: 1.0),
      ),
      builder: (context) {
        final options = <int>[30, 45, 60, 90];
        return Padding(
          padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Dinlenme Süresi',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textHigh,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textMid,
                      size: 20.0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14.0),
              Wrap(
                spacing: 10.0,
                runSpacing: 10.0,
                children: [
                  for (final seconds in options)
                    _RestPresetChip(
                      seconds: seconds,
                      selected: _restPresetSeconds == seconds,
                      onTap: () {
                        AppHaptics.step();
                        Navigator.pop(context);
                        setState(() {
                          _restPresetSeconds = seconds;
                        });
                      },
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Tamamlanan setleri özet ekranına taşır (orada otomatik kaydedilir). Hiç
  /// set yoksa kaydedilecek bir şey yoktur, ekran kapanır.
  void _finishWorkout() {
    if (_finished) return;
    _finished = true;
    if (_completedSets == 0) {
      Navigator.pop(context);
      return;
    }
    AppHaptics.workoutCompleted();
    _workTimer?.cancel();
    _restTimer?.cancel();

    final targetValue = _targetValueForLevel(widget.exercise.level);
    final effectiveSets = List<mli.WorkoutSet>.from(_recordedSets);

    while (effectiveSets.length < _completedSets) {
      effectiveSets.add(
        _isTimed
            ? mli.WorkoutSet(
                reps: 0,
                rir: _defaultRir,
                durationInSeconds: targetValue,
                extraWeightKg: 0.0,
                bodyWeightKg: _lastBodyWeightKg,
              )
            : mli.WorkoutSet(
                reps: targetValue,
                rir: _defaultRir,
                extraWeightKg: 0.0,
                bodyWeightKg: _lastBodyWeightKg,
              ),
      );
    }

    final mliExercise = _mliExercise;

    final workoutEntries = effectiveSets.isEmpty
        ? const <mli.ExerciseWorkoutEntry>[]
        : <mli.ExerciseWorkoutEntry>[
            mli.ExerciseWorkoutEntry(
              exercise: mliExercise,
              sets: effectiveSets,
            ),
          ];

    final muscleLoad = calculateWorkoutLoad(workoutEntries);
    final muscleRir = calculateWorkoutMuscleRir(workoutEntries);
    final totalLoad = muscleLoad.values.fold<double>(
      0.0,
      (sum, val) => sum + val,
    );
    final averageRir = effectiveSets.isEmpty
        ? null
        : effectiveSets.map(effectiveRir).reduce((a, b) => a + b) /
              effectiveSets.length;

    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.workoutSummary,
      (route) => false,
      arguments: WorkoutSummaryArgs(
        exerciseName: widget.exercise.name,
        totalTime: _workElapsed,
        setsCompleted: _completedSets,
        totalSets: _totalSets,
        totalLoad: totalLoad,
        muscleLoad: muscleLoad,
        muscleRir: muscleRir,
        compartmentLoad: calculateWorkoutCompartmentLoad(workoutEntries),
        compartmentRir: calculateWorkoutCompartmentRir(workoutEntries),
        averageRir: averageRir,
        totalReps: _isTimed
            ? 0
            : effectiveSets.fold(0, (sum, set) => sum + set.reps),
        totalHoldSeconds: _isTimed
            ? effectiveSets.fold(
                0,
                (sum, set) => sum + (set.durationInSeconds ?? 0),
              )
            : 0,
      ),
    );
  }

  void _closeSession() {
    Navigator.maybePop(context);
  }

  /// Set girilmişken çıkışta onay ister; onaylanırsa ekranı kapatır.
  Future<void> _confirmExit() async {
    final leave = await confirmSessionExit(context);
    if (leave && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final setIndex = math.min(_completedSets + 1, _totalSets);
    final target = _targetValueForLevel(widget.exercise.level);
    final isTimed = _isTimed;
    final unitTitle = isTimed ? 'Saniye' : 'Tekrar';
    final unitBadge = isTimed ? 'SANİYE' : 'TEKRAR';
    final isWorkoutDone = _completedSets >= _totalSets;
    final restProgress = _restPresetSeconds == 0
        ? 0.0
        : _restRemaining.inSeconds / _restPresetSeconds;

    final targetMuscles = widget.exercise.targetMuscleGroups.isNotEmpty
        ? widget.exercise.targetMuscleGroups
              .map((m) => m.label.toUpperCase())
              .join(' · ')
        : '';

    final scaffold = Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 16.0),
          child: Column(
            children: [
              // 1. ÜST BAR (Minimal & Modern)
              Row(
                children: [
                  _TopIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Kapat',
                    onTap: _closeSession,
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14.0,
                      vertical: 7.0,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(999.0),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8.0,
                          height: 8.0,
                          decoration: BoxDecoration(
                            color: AppColors.iceBlue,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Text(
                          _formatDuration(_workElapsed),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: AppColors.textHigh,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  _TopIconButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Dinlenme süresi',
                    onTap: _openRestSettings,
                  ),
                ],
              ),
              const SizedBox(height: 14.0),

              // ORTA KAYDIRILABİLİR ALAN
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      // 2. HAREKET HERO / DİNLENME ALANI
                      _ExerciseHeroCard(
                        exercise: widget.exercise,
                        isRestRunning: _restRunning,
                        restRemainingText: _formatDuration(_restRemaining),
                        restProgress: restProgress,
                        nextSetText:
                            'Sıradaki: Set $setIndex / $_totalSets · $target $unitTitle',
                      ),
                      const SizedBox(height: 18.0),

                      // 4. İLERLEME (Segmentli Set Göstergesi)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: Row(
                          children: List.generate(_totalSets, (index) {
                            final isCompleted = index < _completedSets;
                            final isCurrent =
                                index == _completedSets && !isWorkoutDone;
                            return Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3.0,
                                ),
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: isCompleted
                                      ? AppColors.emerald
                                      : isCurrent
                                      ? AppColors.textHigh
                                      : AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(999.0),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 18.0),

                      // 3. HAREKET BİLGİLERİ (Güçlü Tipografi & Kas Grupları)
                      Text(
                        widget.exercise.name.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: AppColors.textHigh,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                      ),
                      if (targetMuscles.isNotEmpty) ...[
                        const SizedBox(height: 6.0),
                        Text(
                          targetMuscles,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: AppColors.textMid,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                              ),
                        ),
                      ],
                      const SizedBox(height: 14.0),

                      // Set ve Tekrar / Süre Çipleri
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _TagChip(
                            text: 'SET $setIndex / $_totalSets',
                            textColor: AppColors.textHigh,
                            background: AppColors.surface,
                            borderColor: AppColors.border,
                          ),
                          const SizedBox(width: 10.0),
                          _TagChip(
                            text: 'HEDEF: $target $unitBadge',
                            textColor: AppColors.iceBlue,
                            background: AppColors.iceBlue.withValues(
                              alpha: 0.16,
                            ),
                            borderColor: AppColors.iceBlue.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20.0),

                      // 6. SIRADAKİ (Next Up) KARTI
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 14.0,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14.0),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40.0,
                              height: 40.0,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSoft,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Icon(
                                Icons.fitness_center_rounded,
                                color: AppColors.iceBlue,
                                size: 19.0,
                              ),
                            ),
                            const SizedBox(width: 14.0),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SIRADAKİ',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: AppColors.textMuted,
                                          letterSpacing: 1.2,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 3.0),
                                  Text(
                                    isWorkoutDone
                                        ? 'Antrenman Tamamlandı'
                                        : _restRunning
                                        ? 'Set $setIndex / $_totalSets'
                                        : 'Sonraki set hazır',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: AppColors.textHigh,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  Text(
                                    _repsForLevel(widget.exercise.level),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: AppColors.textMid),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14.0,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12.0),

              // Dinlenme kontrolleri ve ana buton başparmak bölgesinde sabit.
              if (_restRunning) ...[
                RestControls(onAdd: _addRestSeconds, onSkip: _stopRest),
                const SizedBox(height: 12.0),
              ],
              // 5. ANA AKSİYON BUTONU (Seti Tamamla)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _completeSet,
                  style: FilledButton.styleFrom(
                    backgroundColor: isWorkoutDone
                        ? AppColors.emerald
                        : AppColors.volcanic,
                    foregroundColor: AppColors.onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 18.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                    elevation: 0,
                  ),
                  icon: Icon(
                    isWorkoutDone
                        ? Icons.flag_rounded
                        : Icons.check_rounded,
                    size: 22.0,
                  ),
                  label: Text(
                    isWorkoutDone ? 'ANTRENMANI BİTİR' : 'SETİ TAMAMLA',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16.0,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12.0),

              // 8. ALT AKSİYONLAR (DURAKLAT & BİTİR)
              Row(
                children: [
                  Expanded(
                    child: _ActionPillButton(
                      label: _isPaused ? 'DEVAM ET' : 'DURAKLAT',
                      icon: _isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.textHigh,
                      borderColor: AppColors.border,
                      onPressed: _togglePause,
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: _ActionPillButton(
                      label: 'BİTİR',
                      icon: Icons.stop_rounded,
                      backgroundColor: AppColors.volcanic,
                      foregroundColor: AppColors.onAccent,
                      borderColor: AppColors.volcanic,
                      onPressed: _finishWorkout,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    // Hem "Kapat" hem sistem geri tuşu: girilmiş set varsa önce sorulur.
    return PopScope(
      canPop: _completedSets == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: scaffold,
    );
  }
}

// ---------------------------------------------------------------------------
// YARDIMCI WIDGET'LAR
// ---------------------------------------------------------------------------

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999.0),
        onTap: onTap,
        child: Container(
          width: 38.0,
          height: 38.0,
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: Icon(icon, color: AppColors.textHigh, size: 19.0),
        ),
      ),
    );
  }
}

class _ExerciseHeroCard extends StatelessWidget {
  const _ExerciseHeroCard({
    required this.exercise,
    required this.isRestRunning,
    required this.restRemainingText,
    required this.restProgress,
    required this.nextSetText,
  });

  final Exercise exercise;
  final bool isRestRunning;
  final String restRemainingText;
  final double restProgress;
  final String nextSetText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 280.0,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: isRestRunning
              ? AppColors.iceBlue.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: isRestRunning
          // 7. DİNLENME MODU (Büyük Countdown & Progress)
          ? Padding(
              padding: const EdgeInsets.all(22.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12.0,
                      vertical: 5.0,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.iceBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999.0),
                      border: Border.all(
                        color: AppColors.iceBlue.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 14.0,
                          color: AppColors.iceBlue,
                        ),
                        SizedBox(width: 6.0),
                        Text(
                          'DİNLENME',
                          style: TextStyle(
                            color: AppColors.iceBlue,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.0,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14.0),
                  Text(
                    restRemainingText,
                    style: TextStyle(
                      color: AppColors.textHigh,
                      fontSize: 54.0,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 16.0),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999.0),
                    child: LinearProgressIndicator(
                      value: restProgress.clamp(0.0, 1.0),
                      minHeight: 6.0,
                      backgroundColor: AppColors.surfaceSoft,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.iceBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14.0),
                  Text(
                    nextSetText,
                    style: TextStyle(
                      color: AppColors.textMid,
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          // HAREKET GÖRSELİ MODU
          : ClipRRect(
              borderRadius: BorderRadius.circular(14.0),
              child: Stack(
                children: [
                  Positioned.fill(child: _HeroVisual(exercise: exercise)),
                  // Seviye Rozeti
                  Positioned(
                    top: 14.0,
                    right: 14.0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.0,
                        vertical: 5.0,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(999.0),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        exercise.level.label.toUpperCase(),
                        style: TextStyle(
                          color: AppColors.textMid,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Antrenman ekranı hero görselinin asset yolu. Eğimli şınav fotoğrafı yalnız
/// eğimli şınavda kullanılır; adında "incline" geçen diğer hareketler
/// (Incline Dumbbell Press / Curl) kendi id'li görseline (yoksa ikona) düşer.
@visibleForTesting
String heroAssetPathFor(Exercise exercise) {
  final name = exercise.name.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), ' ');
  final isInclinePushUp = exercise.id == 'incline_push_up' ||
      (name.contains('incline') &&
          (name.contains('push up') || name.contains('pushup')));
  return isInclinePushUp
      ? 'assets/images/Incline-pushup.png'
      : 'assets/images/${exercise.id}.png';
}

class _HeroVisual extends StatelessWidget {
  const _HeroVisual({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      heroAssetPathFor(exercise),
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const _HeroFallbackIcon();
      },
    );
  }
}

class _HeroFallbackIcon extends StatelessWidget {
  const _HeroFallbackIcon();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 110.0,
        height: 110.0,
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          Icons.accessibility_new_rounded,
          size: 58.0,
          color: AppColors.textHigh,
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.text,
    required this.textColor,
    required this.background,
    this.borderColor,
  });

  final String text;
  final Color textColor;
  final Color background;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 7.0),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999.0),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _RestPresetChip extends StatelessWidget {
  const _RestPresetChip({
    required this.seconds,
    required this.selected,
    required this.onTap,
  });

  final int seconds;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 9.0),
        decoration: BoxDecoration(
          color: selected ? AppColors.iceBlue : AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(999.0),
          border: Border.all(
            color: selected ? AppColors.iceBlue : AppColors.border,
          ),
        ),
        child: Text(
          '${seconds}s',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: selected ? AppColors.background : AppColors.textHigh,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(14.0),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14.0),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18.0, color: foregroundColor),
            const SizedBox(width: 8.0),
            Text(
              label,
              style: TextStyle(
                color: foregroundColor,
                fontWeight: FontWeight.w800,
                fontSize: 13.0,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
