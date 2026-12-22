// lib/presentation/screens/custom_program_day_session_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart' as domain;
import 'package:calisthenics_app/domain/models/mli_models.dart' as mli;
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/domain/services/muscle_key_mapper.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/presentation/providers/exercise_repository_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/workout_summary_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/set_effort_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

class CustomProgramDaySessionArgs {
  const CustomProgramDaySessionArgs({
    required this.programName,
    required this.day,
  });

  final String programName;
  final CustomProgramDay day;
}

class CustomProgramDaySessionScreen extends ConsumerStatefulWidget {
  const CustomProgramDaySessionScreen({super.key, required this.args});

  final CustomProgramDaySessionArgs args;

  @override
  ConsumerState<CustomProgramDaySessionScreen> createState() =>
      _CustomProgramDaySessionScreenState();
}

class _CustomProgramDaySessionScreenState
    extends ConsumerState<CustomProgramDaySessionScreen> {
  late final List<List<int?>> _actualValues;
  late final List<List<int?>> _actualRirs;
  late final List<List<double?>> _actualExtraWeights;
  late final List<List<double?>> _actualBodyWeights;
  late final List<List<double?>> _actualLoads;
  ExerciseMliResolver _resolver = ExerciseMliResolver();
  Map<String, double> _lastSetLoadByMuscle = <String, double>{};
  Map<MuscleCompartment, double> _lastSetCompartmentLoad =
      <MuscleCompartment, double>{};
  Map<String, double> _workoutLoadByMuscle = <String, double>{};
  Map<String, double> _workoutRirByMuscle = <String, double>{};
  Map<MuscleCompartment, double> _workoutCompartmentLoad =
      <MuscleCompartment, double>{};
  Map<MuscleCompartment, double> _workoutCompartmentRir =
      <MuscleCompartment, double>{};
  static const int _defaultRir = 2;
  static const double _defaultBodyWeightKg = 70.0;
  double _lastBodyWeightKg = _defaultBodyWeightKg;
  double _profileBodyWeightKg = _defaultBodyWeightKg;

  /// Seans içinde hareket başına son girilen dış ağırlık (kg).
  final Map<String, double> _lastLoadByExercise = <String, double>{};
  Timer? _workTimer;
  Duration _workElapsed = Duration.zero;
  bool _workPaused = false;

  /// Özet ekranına bir kez geçilir (çift dokunuş seansı iki kez kaydetmesin).
  bool _finished = false;
  int _restDurationSeconds = 60;
  int _restRemainingSeconds = 0;
  Timer? _restTimer;

  @override
  void initState() {
    super.initState();
    _actualValues = widget.args.day.exercises
        .map((exercise) => List<int?>.filled(exercise.sets, null))
        .toList();
    _actualRirs = widget.args.day.exercises
        .map((exercise) => List<int?>.filled(exercise.sets, null))
        .toList();
    _actualExtraWeights = widget.args.day.exercises
        .map((exercise) => List<double?>.filled(exercise.sets, null))
        .toList();
    _actualBodyWeights = widget.args.day.exercises
        .map((exercise) => List<double?>.filled(exercise.sets, null))
        .toList();
    _actualLoads = widget.args.day.exercises
        .map((exercise) => List<double?>.filled(exercise.sets, null))
        .toList();
    // Program oluşturucunun hedefe göre atadığı dinlenme süresi varsa
    // varsayılan dinlenme olarak kullanılır.
    for (final exercise in widget.args.day.exercises) {
      final rest = exercise.restSeconds;
      if (rest != null && rest > 0) {
        _restDurationSeconds = rest;
        break;
      }
    }
    _loadProfileBodyWeight();
    _loadExerciseDetails();
    _startWorkTimer();
  }

  Future<void> _loadProfileBodyWeight() async {
    final savedWeight = await loadProfileBodyWeightKg();
    if (savedWeight == null || !mounted) return;
    setState(() {
      _profileBodyWeightKg = savedWeight;
      _lastBodyWeightKg = savedWeight;
    });
  }

  Future<void> _loadExerciseDetails() async {
    final exerciseRepository = ref.read(exerciseRepositoryProvider);
    final allExercises = await exerciseRepository.getAllExercises();
    if (!mounted) {
      return;
    }

    setState(() {
      _resolver = ExerciseMliResolver(catalog: allExercises);
    });

    _recalculateWorkoutLoad(widget.args.day);
  }

  domain.Exercise? _resolveExerciseDetail(CustomProgramExercise exercise) {
    return _resolver.resolveDetail(exercise);
  }

  mli.Exercise _buildMliExercise(
    CustomProgramExercise source,
    domain.Exercise? exerciseDetail,
  ) {
    return _resolver.build(source, detail: exerciseDetail);
  }

  void _recalculateWorkoutLoad(CustomProgramDay day) {
    final entries = <mli.ExerciseWorkoutEntry>[];

    for (
      var exerciseIndex = 0;
      exerciseIndex < day.exercises.length;
      exerciseIndex++
    ) {
      final customExercise = day.exercises[exerciseIndex];
      final sets = <mli.WorkoutSet>[];

      for (var setIndex = 0; setIndex < customExercise.sets; setIndex++) {
        final actualValue = _actualValues[exerciseIndex][setIndex];
        if (actualValue == null) {
          continue;
        }

        final rir = _actualRirs[exerciseIndex][setIndex];
        if (rir == null) {
          continue;
        }
        final extraWeightKg =
            _actualExtraWeights[exerciseIndex][setIndex] ?? 0.0;
        final bodyWeightKg = _actualBodyWeights[exerciseIndex][setIndex];
        final loadKg = _actualLoads[exerciseIndex][setIndex];
        sets.add(
          customExercise.isTimed
              ? mli.WorkoutSet(
                  reps: 0,
                  rir: rir,
                  durationInSeconds: actualValue,
                  extraWeightKg: extraWeightKg,
                  bodyWeightKg: bodyWeightKg,
                  loadKg: loadKg,
                )
              : mli.WorkoutSet(
                  reps: actualValue,
                  rir: rir,
                  extraWeightKg: extraWeightKg,
                  bodyWeightKg: bodyWeightKg,
                  loadKg: loadKg,
                ),
        );
      }

      if (sets.isEmpty) {
        continue;
      }

      final exerciseDetail = _resolveExerciseDetail(customExercise);
      final mliExercise = _buildMliExercise(customExercise, exerciseDetail);
      entries.add(mli.ExerciseWorkoutEntry(exercise: mliExercise, sets: sets));
    }

    final totals = calculateWorkoutLoad(entries);
    final rirs = calculateWorkoutMuscleRir(entries);
    final compartmentTotals = calculateWorkoutCompartmentLoad(entries);
    final compartmentRirs = calculateWorkoutCompartmentRir(entries);
    setState(() {
      _workoutLoadByMuscle = totals;
      _workoutRirByMuscle = rirs;
      _workoutCompartmentLoad = compartmentTotals;
      _workoutCompartmentRir = compartmentRirs;
    });
  }

  /// Seans boyunca bir bölgenin biriken yükü: bölgenin alt kompartımanları
  /// kendi MEV / doyum eşikleriyle değerlendirilir ([evaluateRegionLoad]).
  String _feedbackForLoad(String regionKey) =>
      _regionLabel(regionKey, _workoutCompartmentLoad);

  /// Son setin bir bölgeye etkisi – aynı kompartıman eşikleri.
  String _lastSetIndicator(String regionKey) =>
      _regionLabel(regionKey, _lastSetCompartmentLoad);

  String _regionLabel(
    String regionKey,
    Map<MuscleCompartment, double> compartmentLoad,
  ) {
    final region = regionFromKey(regionKey);
    if (region == null) return '';
    return evaluateRegionLoad(region, compartmentLoad).label;
  }

  @override
  void dispose() {
    _workTimer?.cancel();
    _restTimer?.cancel();
    super.dispose();
  }

  void _startWorkTimer() {
    _workTimer?.cancel();
    _workTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_workPaused) {
        setState(() {
          _workElapsed += const Duration(seconds: 1);
        });
      }
    });
  }

  void _togglePause() {
    setState(() {
      _workPaused = !_workPaused;
    });
  }

  int _currentExerciseIndex(CustomProgramDay day) {
    for (var i = 0; i < day.exercises.length; i++) {
      if (_completedForExercise(i) < day.exercises[i].sets) {
        return i;
      }
    }
    return day.exercises.isEmpty ? 0 : day.exercises.length - 1;
  }

  bool _isWorkoutComplete(CustomProgramDay day) {
    for (var i = 0; i < day.exercises.length; i++) {
      if (_completedForExercise(i) < day.exercises[i].sets) {
        return false;
      }
    }
    return true;
  }

  int _totalSets(CustomProgramDay day) {
    return day.exercises.fold(0, (sum, item) => sum + item.sets);
  }

  int _completedSetCount() {
    var total = 0;
    for (final values in _actualValues) {
      total += values.where((value) => value != null).length;
    }
    return total;
  }

  int _completedForExercise(int index) {
    return _actualValues[index].where((value) => value != null).length;
  }

  Future<SetEffortResult?> _askSetEffort(
    CustomProgramExercise exercise,
    mli.Exercise mliExercise,
  ) async {
    final initialLoad =
        _lastLoadByExercise[exercise.exerciseId] ??
        await loadLastLiftedWeightKg(exercise.exerciseId) ??
        exercise.loadKg;
    if (!mounted) return null;
    return showSetEffortSheet(
      context: context,
      exercise: mliExercise,
      isTimed: exercise.isTimed,
      targetValue: exercise.value,
      profileBodyWeightKg: _profileBodyWeightKg,
      initialBodyWeightKg: _lastBodyWeightKg,
      initialLoadKg: initialLoad,
      defaultRir: _defaultRir,
    );
  }

  Future<void> _completeSet(CustomProgramDay day) async {
    if (day.exercises.isEmpty) {
      return;
    }

    if (_isWorkoutComplete(day)) {
      return;
    }

    final index = _currentExerciseIndex(day);
    final setIndex = _actualValues[index].indexWhere((value) => value == null);
    if (setIndex == -1) {
      return;
    }
    final activeExercise = day.exercises[index];
    final targetValue = activeExercise.value;
    final exerciseDetail = _resolveExerciseDetail(activeExercise);
    final mliExercise = _buildMliExercise(activeExercise, exerciseDetail);
    final effort = await _askSetEffort(activeExercise, mliExercise);
    if (!mounted || effort == null) {
      return;
    }

    final setEntry = effort.toWorkoutSet(isTimed: activeExercise.isTimed);
    final load = effort.loadKg;
    if (load != null && load > 0) {
      _lastLoadByExercise[activeExercise.exerciseId] = load;
      unawaited(saveLastLiftedWeightKg(activeExercise.exerciseId, load));
    }
    final setLoad = calculateMuscleLoad(exercise: mliExercise, set: setEntry);
    final setCompartmentLoad = calculateCompartmentLoad(
      exercise: mliExercise,
      set: setEntry,
    );

    setState(() {
      _actualValues[index][setIndex] = targetValue;
      _actualRirs[index][setIndex] = effort.rir;
      _actualExtraWeights[index][setIndex] = effort.extraWeightKg;
      _actualBodyWeights[index][setIndex] = effort.bodyWeightKg;
      _actualLoads[index][setIndex] = effort.loadKg;
      _lastBodyWeightKg = effort.bodyWeightKg;
      _lastSetLoadByMuscle = setLoad;
      _lastSetCompartmentLoad = setCompartmentLoad;
    });

    _recalculateWorkoutLoad(day);

    if (_isWorkoutComplete(day)) {
      _finishSession(day);
    } else {
      AppHaptics.setCompleted();
      _startRestTimer();
    }
  }

  /// "Bitir": tamamlanan setleri özet ekranına taşır (orada otomatik
  /// kaydedilir). Hiç set yoksa kaydedilecek bir şey yoktur, ekran kapanır.
  void _finishEarly(CustomProgramDay day) {
    if (_completedSetCount() == 0) {
      Navigator.pop(context);
      return;
    }
    _finishSession(day);
  }

  /// Set girilmişken çıkışta onay ister; onaylanırsa ekranı kapatır.
  Future<void> _confirmExit() async {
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
    if (leave == true && mounted) Navigator.pop(context);
  }

  /// Tamamlanan setlerin toplamı: tekrarlı hareketlerde tekrar, süreli
  /// hareketlerde saniye.
  int _completedTotal(CustomProgramDay day, {required bool timed}) {
    var total = 0;
    for (final (i, exercise) in day.exercises.indexed) {
      if (exercise.isTimed != timed) continue;
      total += _actualValues[i].fold(0, (sum, value) => sum + (value ?? 0));
    }
    return total;
  }

  void _finishSession(CustomProgramDay day) {
    if (_finished) return;
    _finished = true;
    AppHaptics.workoutCompleted();
    _workTimer?.cancel();
    _restTimer?.cancel();

    final totalSetsCount = _totalSets(day);
    final completedSetsCount = _completedSetCount();

    double totalLoad = _workoutLoadByMuscle.values.fold(
      0.0,
      (sum, val) => sum + val,
    );
    if (totalLoad <= 0) {
      final durationMinutes = _workElapsed.inSeconds > 0
          ? _workElapsed.inSeconds / 60.0
          : 1.0;
      totalLoad = durationMinutes * 100 * 1.25;
    }

    final Map<String, double> muscleLoad = Map<String, double>.from(
      _workoutLoadByMuscle,
    );
    if (muscleLoad.isEmpty) {
      muscleLoad['Genel'] = totalLoad;
    }

    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.workoutSummary,
      (route) => false,
      arguments: WorkoutSummaryArgs(
        exerciseName: '${widget.args.programName} - ${day.name}',
        totalTime: _workElapsed,
        setsCompleted: completedSetsCount,
        totalSets: totalSetsCount,
        totalLoad: totalLoad,
        muscleLoad: muscleLoad,
        muscleRir: _workoutRirByMuscle,
        compartmentLoad: _workoutCompartmentLoad,
        compartmentRir: _workoutCompartmentRir,
        totalReps: _completedTotal(day, timed: false),
        totalHoldSeconds: _completedTotal(day, timed: true),
        autoSave: true,
      ),
    );
  }

  void _startRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restRemainingSeconds = _restDurationSeconds;
    });

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restRemainingSeconds <= 1) {
        timer.cancel();
        AppHaptics.restFinished();
        setState(() {
          _restRemainingSeconds = 0;
        });
        return;
      }

      setState(() {
        _restRemainingSeconds -= 1;
      });
    });
  }

  void _stopRestTimer() {
    _restTimer?.cancel();
    AppHaptics.step();
    setState(() {
      _restRemainingSeconds = 0;
    });
  }

  void _addRestSeconds(int seconds) {
    if (_restRemainingSeconds <= 0) {
      return;
    }
    AppHaptics.step();
    setState(() {
      _restRemainingSeconds += seconds;
    });
  }

  String _formatSeconds(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final minuteLabel = minutes.toString().padLeft(2, '0');
    final secondLabel = seconds.toString().padLeft(2, '0');
    return '$minuteLabel:$secondLabel';
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _openRestSheet() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) {
        var tempValue = _restDurationSeconds.toDouble();
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dinlenme süresi', style: AppText.cardTitle),
                  const SizedBox(height: AppSpace.sm),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${tempValue.toInt()}',
                          style: AppText.metricL,
                        ),
                        TextSpan(text: ' sn', style: AppText.unit),
                      ],
                    ),
                  ),
                  Slider(
                    value: tempValue,
                    min: 30.0,
                    max: 180.0,
                    divisions: 15,
                    activeColor: AppColors.textHigh,
                    inactiveColor: AppColors.hairlineStrong,
                    label: '${tempValue.toInt()} sn',
                    onChanged: (value) {
                      AppHaptics.step();
                      setModalState(() {
                        tempValue = value;
                      });
                    },
                  ),
                  const SizedBox(height: 8.0),
                  PrimaryButton(
                    label: 'Dinlenmeyi Başlat',
                    onPressed: () {
                      Navigator.pop(context, tempValue.toInt());
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (selected == null) {
      return;
    }

    setState(() {
      _restDurationSeconds = selected;
    });
    _startRestTimer();
  }

  static String _formatKg(double kg) =>
      kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final day = widget.args.day;
    final activeIndex = _currentExerciseIndex(day);
    final activeExercise = day.exercises.isEmpty
        ? null
        : day.exercises[activeIndex];
    final activeSet = activeExercise == null
        ? 0
        : (_completedForExercise(activeIndex) + 1).clamp(
            1,
            activeExercise.sets,
          );
    final isWorkoutDone = _isWorkoutComplete(day);
    final actionLabel = isWorkoutDone ? 'Antrenmanı Tamamla' : 'Seti Tamamla';
    final targetLabel = activeExercise == null
        ? '—'
        : '${activeExercise.value} ${activeExercise.isTimed ? 'sn' : 'tekrar'}'
              '${activeExercise.loadKg != null ? ' · ${_formatKg(activeExercise.loadKg!)} kg' : ''}';
    final nextLabel = activeExercise == null
        ? 'Egzersiz bulunamadı'
        : isWorkoutDone
        ? 'Antrenman tamamlandı'
        : _restRemainingSeconds > 0
        ? 'Dinlenme ${_formatSeconds(_restRemainingSeconds)}'
        : activeExercise.exerciseName;
    final nextDetail = activeExercise == null
        ? ''
        : '${activeExercise.sets} set · ${activeExercise.isTimed ? '${activeExercise.value} sn' : '${activeExercise.value} tekrar'}';
    final restProgress = _restDurationSeconds == 0
        ? 0.0
        : (_restRemainingSeconds / _restDurationSeconds).clamp(0.0, 1.0);
    final activeDetail = activeExercise == null
        ? null
        : _resolveExerciseDetail(activeExercise);
    final activeWeights =
        activeDetail?.compartmentWeights ?? const <MuscleCompartment, double>{};

    final scaffold = Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            AppSpace.lg,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _SessionTopIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Kapat',
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const Spacer(),
                  StatusDot(
                    color: _workPaused ? AppColors.amber : AppColors.emerald,
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Text(
                    _formatDuration(_workElapsed),
                    style: AppText.metricS.copyWith(fontSize: 17),
                  ),
                  const Spacer(),
                  _SessionTopIconButton(
                    icon: Icons.timer_outlined,
                    tooltip: 'Dinlenme süresi',
                    onTap: _openRestSheet,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SessionHeroCard(
                        exercise: activeDetail,
                        weights: activeWeights,
                      ),
                      const SizedBox(height: AppSpace.xxl),
                      Text(
                        trUpper(
                          activeExercise == null
                              ? 'Set —'
                              : 'Set $activeSet / ${activeExercise.sets}',
                        ),
                        style: AppText.sectionLabel,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        activeExercise?.exerciseName ?? 'Antrenman',
                        style: AppText.pageTitle,
                      ),
                      const SizedBox(height: AppSpace.lg),
                      SegmentedBar(
                        value: activeExercise == null
                            ? 0
                            : _completedForExercise(activeIndex) /
                                  activeExercise.sets,
                        segments: activeExercise?.sets.clamp(1, 12) ?? 1,
                        height: 4,
                        gap: 4,
                        color: AppColors.textHigh,
                      ),
                      const SizedBox(height: AppSpace.xl),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: MetricValue(
                                value: targetLabel,
                                label: 'Hedef',
                                style: AppText.metricS.copyWith(fontSize: 17),
                              ),
                            ),
                            const Hairline.vertical(),
                            const SizedBox(width: AppSpace.lg),
                            Expanded(
                              child: MetricValue(
                                value: '${_completedSetCount()}',
                                unit: '/${_totalSets(day)}',
                                label: 'Toplam set',
                                style: AppText.metricS.copyWith(fontSize: 17),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.xxl),
                      AppSurface(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                          vertical: AppSpace.md + 2,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    trUpper('Sıradaki'),
                                    style: AppText.sectionLabel,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    nextLabel,
                                    style: AppText.body.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (nextDetail.isNotEmpty)
                                    Text(nextDetail, style: AppText.caption),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      if (_lastSetLoadByMuscle.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.section),
                        _LastSetLoadCard(
                          loads: _lastSetLoadByMuscle,
                          indicatorForLoad: _lastSetIndicator,
                        ),
                      ],
                      if (_workoutLoadByMuscle.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.section),
                        _WorkoutLoadCard(
                          loads: _workoutLoadByMuscle,
                          feedbackForLoad: _feedbackForLoad,
                        ),
                      ],
                      const SizedBox(height: AppSpace.lg),
                    ],
                  ),
                ),
              ),
              if (_restRemainingSeconds > 0) ...[
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    Text(
                      'Dinlenme',
                      style: AppText.caption.copyWith(color: AppColors.textMid),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Text(
                      _formatSeconds(_restRemainingSeconds),
                      style: AppText.metricS.copyWith(fontSize: 15),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _addRestSeconds(30),
                      child: Text(
                        '+30 sn',
                        style: AppText.caption.copyWith(
                          color: AppColors.textHigh,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.lg),
                    GestureDetector(
                      onTap: _stopRestTimer,
                      child: Text(
                        'Bitir',
                        style: AppText.caption.copyWith(
                          color: AppColors.textHigh,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                SegmentedBar(
                  value: restProgress.toDouble(),
                  segments: 30,
                  height: 4,
                  gap: 2,
                  color: AppColors.amber,
                ),
              ],
              const SizedBox(height: AppSpace.md),
              PrimaryButton(
                label: actionLabel,
                icon: Icons.check_rounded,
                onPressed: activeExercise == null
                    ? null
                    : isWorkoutDone
                    ? () => _finishSession(day)
                    : () => _completeSet(day),
              ),
              const SizedBox(height: AppSpace.sm),
              Row(
                children: [
                  Expanded(
                    child: GhostButton(
                      label: _workPaused ? 'Devam Et' : 'Duraklat',
                      icon: _workPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      expand: true,
                      onPressed: _togglePause,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: GhostButton(
                      key: const ValueKey('session-finish'),
                      label: 'Bitir',
                      icon: Icons.stop_rounded,
                      expand: true,
                      foregroundColor: AppColors.textMid,
                      onPressed: () => _finishEarly(day),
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
      canPop: _completedSetCount() == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: scaffold,
    );
  }
}

class _SessionTopIconButton extends StatelessWidget {
  const _SessionTopIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      color: AppColors.textHigh,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        fixedSize: const Size(40, 40),
        side: BorderSide(
          color: AppColors.hairlineStrong,
          width: AppSpace.hairline,
        ),
      ),
    );
  }
}

/// Aktif egzersizin üst kartı: varsayılan olarak 2 fazlı form önizlemesi
/// ([ExerciseFormPreview]); sağ üstteki `Form` / `Kaslar` geçişiyle aynı
/// kartta kas haritasına ([AnatomicalMuscleMap]) dönülebilir. Egzersiz
/// değiştiğinde önizleme yeni hareketin animasyonuna güncellenir.
class _SessionHeroCard extends StatefulWidget {
  const _SessionHeroCard({required this.exercise, required this.weights});

  final domain.Exercise? exercise;
  final Map<MuscleCompartment, double> weights;

  @override
  State<_SessionHeroCard> createState() => _SessionHeroCardState();
}

class _SessionHeroCardState extends State<_SessionHeroCard> {
  bool _showForm = true;

  Widget _toggle() {
    return SizedBox(
      width: 120,
      child: AppSegmentedControl<bool>(
        values: const [true, false],
        labelOf: (v) => v ? 'Form' : 'Kaslar',
        selected: _showForm,
        onChanged: (v) => setState(() => _showForm = v),
        height: 28,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    if (exercise != null && _showForm) {
      // Egzersiz değişince (set tamamlanıp sıradakine geçildiğinde) yeni
      // anahtar → önizleme yeni hareketin varsayılan açısı ve fazıyla başlar.
      return ExerciseFormPreview(
        key: ValueKey('session-form-${exercise.id}'),
        exercise: exercise,
        headerTrailing: _toggle(),
      );
    }
    final weights = widget.weights;
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.lg,
        AppSpace.lg,
        AppSpace.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  trUpper('Hedef Kaslar'),
                  style: AppText.sectionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (exercise != null) ...[
                const SizedBox(width: AppSpace.sm),
                _toggle(),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Center(
            child: weights.isEmpty
                ? SizedBox(
                    height: 200,
                    child: Icon(
                      Icons.accessibility_new_outlined,
                      size: 56,
                      color: AppColors.textMuted,
                    ),
                  )
                : AnatomicalMuscleMap(
                    intensities: weights,
                    height: 220,
                    spacing: AppSpace.xxl,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Bölge anahtarlı yükleri ince barlarla listeler.
class _LoadList extends StatelessWidget {
  const _LoadList({
    required this.title,
    required this.loads,
    required this.valueLabel,
  });

  final String title;
  final Map<String, double> loads;
  final String Function(MapEntry<String, double>) valueLabel;

  @override
  Widget build(BuildContext context) {
    final sorted = loads.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = sorted.isEmpty ? 1.0 : sorted.first.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title,
          padding: const EdgeInsets.only(bottom: AppSpace.md),
        ),
        for (final (i, entry) in sorted.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.md),
          Row(
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  regionFromKey(entry.key)?.label ?? entry.key,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              Expanded(
                child: SegmentedBar(
                  value: max <= 0 ? 0 : entry.value / max,
                  segments: 16,
                  height: 3,
                  color: AppColors.textHigh,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Text(
                valueLabel(entry),
                style: AppText.caption.copyWith(color: AppColors.textMid),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

String _withStatus(String value, String status) =>
    status.isEmpty ? value : '$value · $status';

class _WorkoutLoadCard extends StatelessWidget {
  const _WorkoutLoadCard({required this.loads, required this.feedbackForLoad});

  final Map<String, double> loads;

  /// Bölge anahtarı → durum etiketi.
  final String Function(String) feedbackForLoad;

  @override
  Widget build(BuildContext context) {
    return _LoadList(
      title: 'Kas yük sonucu',
      loads: loads,
      valueLabel: (e) =>
          _withStatus('${e.value.round()}', feedbackForLoad(e.key)),
    );
  }
}

class _LastSetLoadCard extends StatelessWidget {
  const _LastSetLoadCard({required this.loads, required this.indicatorForLoad});

  final Map<String, double> loads;

  /// Bölge anahtarı → durum etiketi.
  final String Function(String) indicatorForLoad;

  @override
  Widget build(BuildContext context) {
    return _LoadList(
      title: 'Son set etkisi',
      loads: loads,
      valueLabel: (e) =>
          _withStatus('+${e.value.round()}', indicatorForLoad(e.key)),
    );
  }
}
