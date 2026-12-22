// lib/presentation/screens/workout_summary_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:calisthenics_app/core/local_storage/workout_history_storage.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/muscle_load_snapshot.dart';
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/services/muscle_key_mapper.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';
import 'package:calisthenics_app/data/services/firestore_service.dart';

// ─── Model ───────────────────────────────────────────────────────────────────
class WorkoutSummaryArgs {
  const WorkoutSummaryArgs({
    required this.exerciseName,
    required this.totalTime,
    required this.setsCompleted,
    required this.totalSets,
    required this.totalLoad,
    required this.muscleLoad,
    this.muscleRir = const {},
    this.compartmentLoad = const {},
    this.compartmentRir = const {},
    this.averageRir,
    this.totalReps = 0,
    this.totalHoldSeconds = 0,
    this.autoSave = false,
  });

  final String exerciseName;
  final Duration totalTime;
  final int setsCompleted;
  final int totalSets;
  final double totalLoad;
  final Map<String, double> muscleLoad;
  final Map<String, double> muscleRir;

  /// 18 kompartıman bazında seans yükü (v2). Boşsa [muscleLoad] bölünür.
  final Map<MuscleCompartment, double> compartmentLoad;

  /// Kompartıman bazında yük ağırlıklı ortalama RIR.
  final Map<MuscleCompartment, double> compartmentRir;
  final double? averageRir;

  /// Tamamlanan tekrar toplamı (süreli setler hariç).
  final int totalReps;

  /// Süreli (izometrik) setlerde tutulan toplam saniye.
  final int totalHoldSeconds;

  /// Seans, özet açılır açılmaz kaydedilir; kullanıcının ayrıca kaydetmesi
  /// gerekmez.
  final bool autoSave;

  /// Kompartıman + bölge görünümü (eşlenemeyen `Genel` vb. korunur).
  MuscleLoadSnapshot get load => compartmentLoad.isNotEmpty
      ? MuscleLoadSnapshot(compartments: compartmentLoad)
      : MuscleLoadSnapshot.parse(legacyRaw: muscleLoad);

  /// Eski sürümlerin okuduğu bölge anahtarlı harita (`chest` … `legs`);
  /// kompartıman verisi yoksa gelen harita (ör. `Genel`) aynen kullanılır.
  Map<String, double> get legacyMuscleLoad =>
      compartmentLoad.isNotEmpty ? load.legacyRegionLoad : muscleLoad;

  /// Kompartıman RIR'ı; yalnızca eski anahtarlar varsa her kompartıman,
  /// bölgesine eşlenen anahtarın RIR'ını alır.
  Map<MuscleCompartment, double> get effectiveCompartmentRir {
    if (compartmentRir.isNotEmpty) return compartmentRir;
    final result = <MuscleCompartment, double>{};
    muscleRir.forEach((key, rir) {
      for (final c in expandRecoveryKey(key)) {
        result[c] = rir;
      }
    });
    return result;
  }
}

/// Seansın durumuna göre kısa, adla hitap eden kutlama mesajı.
String workoutCongratsMessage({
  required String name,
  required int setsCompleted,
  required int totalSets,
  required int streak,
}) {
  if (setsCompleted <= 0) {
    return 'Bugünlük bu kadar $name. Hazır olduğunda buradayız.';
  }
  if (setsCompleted < totalSets) {
    return 'Eline sağlık $name! $setsCompleted seti tamamladın, '
        'her set seni ileri taşır.';
  }
  if (streak >= 3) {
    return 'Harikasın $name! Tüm setler tamam ve $streak gündür '
        'hiç ara vermedin.';
  }
  return 'Harika iş çıkardın $name! Planladığın tüm setleri tamamladın.';
}

enum _SaveStatus { idle, saving, saved, failed }

// ─── Screen ──────────────────────────────────────────────────────────────────
class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({super.key, required this.args});

  final WorkoutSummaryArgs args;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() =>
      _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen> {
  final DateTime _completedAt = DateTime.now();
  late _SaveStatus _status = widget.args.autoSave
      ? _SaveStatus.saving
      : _SaveStatus.idle;

  // Yeniden denemede daha önce yazılan parça ikinci kez kaydedilmez.
  bool _firestoreSynced = false;
  bool _historySaved = false;
  bool _summarySaved = false;

  /// Cihazda kayıtlı antrenman tarihleri (seri, çevrimdışıyken de doğru olsun).
  List<DateTime> _localDates = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    if (widget.args.autoSave) await _persist();
    if (!mounted) return;
    try {
      final summaries = await ref
          .read(workoutSummaryStorageProvider)
          .loadSummaries();
      if (!mounted) return;
      setState(() => _localDates = [for (final s in summaries) s.date]);
    } catch (_) {
      // Yerel geçmiş okunamazsa seri bulut geçmişinden hesaplanır.
    }
  }

  Future<void> _syncToFirestore({required DateTime completedAt}) async {
    if (_firestoreSynced) return;
    _firestoreSynced = true;

    try {
      final sessionData = <String, dynamic>{
        'completedAt': completedAt.toIso8601String(),
        'durationSeconds': widget.args.totalTime.inSeconds,
        'exercisesDone': [widget.args.exerciseName],
        'totalMliWorkload': widget.args.totalLoad,
        'muscleWorkloads': widget.args.legacyMuscleLoad,
        'compartmentWorkloads': widget.args.load.compartmentsByKey,
        'schemaVersion': kMuscleDataSchemaVersion,
        'exerciseName': widget.args.exerciseName,
        'totalDurationSeconds': widget.args.totalTime.inSeconds,
        'exercises': [
          {
            'name': widget.args.exerciseName,
            'setsCompleted': widget.args.setsCompleted,
            'totalSets': widget.args.totalSets,
          },
        ],
        'totalLoad': widget.args.totalLoad,
        'muscleLoad': widget.args.legacyMuscleLoad,
        'setsCompleted': widget.args.setsCompleted,
        'totalSets': widget.args.totalSets,
      };

      final firestore = ref.read(firestoreServiceProvider);
      final recovery = buildCompartmentRecovery(
        compartmentLoad: widget.args.load.compartments,
        compartmentRir: widget.args.effectiveCompartmentRir,
        completedAt: completedAt,
        defaultRir: widget.args.averageRir ?? kDefaultRir,
      );

      await Future.wait([
        firestore.saveWorkoutSession(sessionData),
        if (recovery.isNotEmpty) firestore.saveSessionRecovery(recovery),
      ]);
    } catch (_) {
      // Sessiz hata yakalama: UI akışını engellemez, sonraki denemede yinelenir
      _firestoreSynced = false;
    }
  }

  // ── Business Logic ──────────────────────────────────────────────────────────
  /// Seansı cihaza yazar ve bulut eşitlemesini başlatır. Bulut beklenmez:
  /// Firestore yazımı çevrimdışıyken sunucu onayına kadar tamamlanmaz.
  Future<void> _persist() async {
    final args = widget.args;
    final history = ref.read(workoutHistoryStorageProvider);
    final summaries = ref.read(workoutSummaryStorageProvider);
    unawaited(_syncToFirestore(completedAt: _completedAt));

    _SaveStatus result;
    try {
      if (!_historySaved) {
        await history.saveSession(
          WorkoutSessionEntry(
            exerciseName: args.exerciseName,
            totalTimeSeconds: args.totalTime.inSeconds,
            setsCompleted: args.setsCompleted,
            totalSets: args.totalSets,
            completedAt: _completedAt,
          ),
        );
        _historySaved = true;
      }
      if (!_summarySaved) {
        await summaries.saveSummary(
          WorkoutSummaryEntry(
            date: _completedAt,
            totalLoad: args.totalLoad,
            muscleLoad: args.legacyMuscleLoad,
            duration: args.totalTime.inSeconds,
            load: args.load,
          ),
        );
        _summarySaved = true;
      }
      result = _SaveStatus.saved;
    } catch (_) {
      result = _SaveStatus.failed;
    }
    if (mounted) setState(() => _status = result);
  }

  /// Elle kaydetme ve yeniden deneme. Kayıt başarısızsa ekranda kalınır;
  /// setler kaybolmaz.
  Future<void> _save() async {
    if (_status == _SaveStatus.saving) return;
    setState(() => _status = _SaveStatus.saving);
    await _persist();
    if (!mounted || widget.args.autoSave || _status != _SaveStatus.saved) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.emerald,
              size: 18,
            ),
            const SizedBox(width: 10),
            const Text('Seans kaydedildi'),
          ],
        ),
      ),
    );
    _goHome(context);
  }

  // ── Helpers ─────────────────────────────────────────────────────────────
  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  void _goHome(BuildContext context) {
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.home,
      (route) => false,
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final load = widget.args.load;
    final sortedMuscles = load.regions.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalMuscleLoad = load.mappedTotal;
    final sessions = ref.watch(workoutHistoryProvider).valueOrNull ?? const [];
    final streak = calculateStreakFromDates([
      _completedAt,
      ..._localDates,
      for (final s in sessions) s.completedAt,
    ]);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xxl,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            _buildHeader(streak),
            const SizedBox(height: AppSpace.xxl),
            _buildMetricGrid(streak),
            const SizedBox(height: AppSpace.section),
            _buildMuscleCard(load, sortedMuscles, totalMuscleLoad),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.md,
            AppSpace.page,
            AppSpace.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            border: Border(
              top: BorderSide(
                color: AppColors.hairline,
                width: AppSpace.hairline,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ..._buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions() {
    final leave = GhostButton(
      key: const ValueKey('summary-discard'),
      label: 'Kaydetmeden Çık',
      icon: Icons.logout_rounded,
      expand: true,
      onPressed: () => _goHome(context),
    );
    switch (_status) {
      case _SaveStatus.idle:
        return [
          PrimaryButton(
            key: const ValueKey('summary-save'),
            label: 'Seansı Kaydet ve Bitir',
            onPressed: _save,
          ),
          const SizedBox(height: AppSpace.sm),
          leave,
        ];
      case _SaveStatus.saving:
        return const [PrimaryButton(label: 'Kaydediliyor', onPressed: null)];
      case _SaveStatus.saved:
        return [
          _SaveNote(
            icon: Icons.check_circle_outline_rounded,
            color: AppColors.emerald,
            text: 'Seansın kaydedildi',
          ),
          PrimaryButton(
            key: const ValueKey('summary-home'),
            label: 'Ana Sayfaya Dön',
            onPressed: () => _goHome(context),
          ),
        ];
      case _SaveStatus.failed:
        return [
          _SaveNote(
            icon: Icons.error_outline_rounded,
            color: AppColors.danger,
            text: 'Seans kaydedilemedi. Setlerin bu ekranda duruyor.',
          ),
          PrimaryButton(
            key: const ValueKey('summary-retry'),
            label: 'Tekrar Dene',
            onPressed: _save,
          ),
          const SizedBox(height: AppSpace.sm),
          leave,
        ];
    }
  }

  // ── Header ──────────────────────────────────────────────────────────────
  Widget _buildHeader(int streak) {
    final args = widget.args;
    final hasSets = args.setsCompleted > 0;
    return Column(
      children: [
        SegmentedRing(
          value: args.totalSets > 0 ? args.setsCompleted / args.totalSets : 0,
          size: 112,
          strokeWidth: 8,
          segments: args.totalSets.clamp(1, 30),
          gapDegrees: 4,
          child: Icon(
            hasSets ? Icons.emoji_events_outlined : Icons.flag_outlined,
            size: 40,
            color: hasSets ? AppColors.ring : AppColors.textMuted,
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text(
          hasSets ? 'Antrenman Tamamlandı' : 'Antrenman Bitti',
          textAlign: TextAlign.center,
          style: AppText.pageTitle,
        ),
        const SizedBox(height: AppSpace.xs),
        Text(
          args.exerciseName,
          textAlign: TextAlign.center,
          style: AppText.bodyMuted,
        ),
        const SizedBox(height: AppSpace.md),
        Text(
          workoutCongratsMessage(
            name: ref.watch(currentUserFirstNameProvider),
            setsCompleted: args.setsCompleted,
            totalSets: args.totalSets,
            streak: streak,
          ),
          key: const ValueKey('summary-congrats'),
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  // ── Metric Grid ─────────────────────────────────────────────────────────
  Widget _buildMetricGrid(int streak) {
    final args = widget.args;
    final metrics = <Widget>[
      MetricValue(
        key: const ValueKey('summary-sets'),
        value: '${args.setsCompleted}',
        unit: '/${args.totalSets}',
        label: 'Toplam set',
      ),
      if (args.totalReps > 0 || args.totalHoldSeconds == 0)
        MetricValue(
          key: const ValueKey('summary-reps'),
          value: '${args.totalReps}',
          label: 'Toplam tekrar',
        ),
      if (args.totalHoldSeconds > 0)
        MetricValue(
          key: const ValueKey('summary-hold'),
          value: '${args.totalHoldSeconds}',
          unit: 'sn',
          label: 'Statik süre',
        ),
      MetricValue(
        value: _formatDuration(args.totalTime),
        unit: args.totalTime.inHours > 0 ? 'sa' : 'dk',
        label: 'Toplam süre',
      ),
      if (args.averageRir != null)
        MetricValue(
          value: args.averageRir!.toStringAsFixed(1),
          label: 'Ort. RIR',
        ),
    ];
    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MetricValue(
            key: const ValueKey('summary-load'),
            value: args.totalLoad.round().toString(),
            unit: 'MLI',
            label: 'Kazanılan toplam yük',
            style: AppText.metricXL,
          ),
          const SizedBox(height: AppSpace.lg),
          const Hairline(),
          // İki sütun: dar ekranda ve büyük yazıda değerler kesilmez.
          for (var i = 0; i < metrics.length; i += 2) ...[
            const SizedBox(height: AppSpace.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: metrics[i]),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: i + 1 < metrics.length
                      ? metrics[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
          if (args.setsCompleted > 0) ...[
            const SizedBox(height: AppSpace.lg),
            const Hairline(),
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                TintedIconBox(
                  icon: Icons.local_fire_department_outlined,
                  color: AppColors.brandAmber,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: MetricValue(
                    key: const ValueKey('summary-streak'),
                    value: '$streak',
                    unit: 'gün seri',
                    label: streak > 1
                        ? 'Serin devam ediyor'
                        : 'Yeni bir seri başlattın',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Muscle Load Card ────────────────────────────────────────────────────
  Widget _buildMuscleCard(
    MuscleLoadSnapshot load,
    List<MapEntry<MuscleRegion, double>> sortedMuscles,
    double totalMuscleLoad,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          'Kas grubu yük dağılımı',
          padding: EdgeInsets.only(bottom: AppSpace.md),
        ),
        AppSurface(
          child: sortedMuscles.isEmpty
              ? _buildEmptyMuscleState()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (load.compartments.isNotEmpty) ...[
                      Center(
                        child: AnatomicalMuscleMap(
                          intensities: load.compartments,
                          height: 200,
                          spacing: AppSpace.xl,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      const Hairline(),
                      const SizedBox(height: AppSpace.lg),
                    ],
                    for (final (i, entry) in sortedMuscles.indexed) ...[
                      if (i > 0) const SizedBox(height: AppSpace.lg),
                      _MuscleLoadRow(
                        muscleName: entry.key.label,
                        evaluation: evaluateRegionLoad(
                          entry.key,
                          load.compartments,
                        ),
                        load: entry.value,
                        ratio: totalMuscleLoad > 0
                            ? entry.value / totalMuscleLoad
                            : 0.0,
                        compartments: [
                          for (final c in entry.key.compartments)
                            if ((load.compartments[c] ?? 0) > 0)
                              MapEntry(c, load.compartments[c]!),
                        ]..sort((a, b) => b.value.compareTo(a.value)),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyMuscleState() {
    return Row(
      children: [
        Icon(Icons.info_outline_rounded, color: AppColors.textMuted, size: 18),
        SizedBox(width: AppSpace.sm),
        Text('Kas yükü verisi mevcut değil.', style: AppText.bodyMuted),
      ],
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

/// Alt çubukta kayıt durumunu bildiren tek satır.
class _SaveNote extends StatelessWidget {
  const _SaveNote({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: AppText.caption)),
        ],
      ),
    );
  }
}

class _MuscleLoadRow extends StatelessWidget {
  const _MuscleLoadRow({
    required this.muscleName,
    required this.evaluation,
    required this.load,
    required this.ratio,
    this.compartments = const [],
  });

  final String muscleName;

  /// Bölge durumu: alt kompartımanların MEV / doyum eşiklerinden türetilir.
  final MliEvaluation evaluation;
  final double load;
  final double ratio;

  /// Bölgenin kompartıman ayrıntısı (Türkçe etiket + yük).
  final List<MapEntry<MuscleCompartment, double>> compartments;

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    switch (evaluation.level) {
      case MliStimulusLevel.optimal:
        statusColor = AppColors.emerald;
      case MliStimulusLevel.understimulated:
        statusColor = AppColors.textMuted;
      case MliStimulusLevel.overload:
        statusColor = AppColors.amber;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                muscleName,
                style: AppText.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            StatusDot(color: statusColor),
            const SizedBox(width: 6),
            Text(
              evaluation.label,
              style: AppText.caption.copyWith(fontSize: 11),
            ),
            const SizedBox(width: AppSpace.md),
            SizedBox(
              width: 44,
              child: Text(
                '${load.round()}',
                textAlign: TextAlign.right,
                style: AppText.metricS.copyWith(fontSize: 15),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        SegmentedBar(
          value: ratio.clamp(0.0, 1.0).toDouble(),
          segments: 20,
          color: AppColors.textHigh,
        ),
        if (compartments.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                for (final c in compartments)
                  '${c.key.label} ${c.value.round()} '
                      '${evaluateCompartmentLoad(c.key, c.value).label}',
              ].join('  ·  '),
              style: AppText.caption.copyWith(fontSize: 11.5),
            ),
          ),
      ],
    );
  }
}
