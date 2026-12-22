// lib/presentation/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/exercise_mli_resolver.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';
import 'package:calisthenics_app/domain/services/program_preview.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/theme_mode_provider.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/level_test_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/program_editing.dart';
import 'package:calisthenics_app/presentation/widgets/rank_chip.dart';
import 'package:calisthenics_app/presentation/widgets/recovery_readiness_style.dart';
import 'package:calisthenics_app/presentation/widgets/scientific_model_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.showBottomNav = true});

  final bool showBottomNav;

  @override
  Widget build(BuildContext context) {
    return HomeTodayScreen(showBottomNav: showBottomNav);
  }
}

/// Hero kartın metinleri: aktif programın bugünkü ya da sıradaki günü.
class HomeInsightData {
  const HomeInsightData({
    this.tag = 'Bugünün antrenmanı',
    required this.workoutTitle,
    required this.workoutFocus,
  });

  final String tag;
  final String workoutTitle;
  final String workoutFocus;
}

/// Ana ekranın gösterdiği, provider'lardan salt okunarak türetilmiş özet.
class _DashboardData {
  _DashboardData({
    required this.weekDays,
    required this.doneDays,
    required this.today,
    required this.streak,
    required this.lastSession,
    required this.weekLoad,
    required this.prevWeekLoad,
    required this.weekDurationSeconds,
    required this.weekWorkouts,
    required this.topRegion,
  });

  final List<DateTime> weekDays;
  final Set<DateTime> doneDays;
  final DateTime today;
  final int streak;

  /// En son tamamlanan seans (kayıt yoksa `null`).
  final WorkoutSessionSummary? lastSession;

  double? get lastLoad => lastSession?.totalMliWorkload;

  /// Bu hafta, bugünden önce antrenman yapılan gün sayısı.
  int get doneBeforeToday =>
      doneDays.where((d) => weekDays.contains(d) && d.isBefore(today)).length;
  final double weekLoad;
  final double prevWeekLoad;
  final int weekDurationSeconds;
  final int weekWorkouts;
  final MuscleRegion? topRegion;

  int get activeDays => doneDays.where((d) => weekDays.contains(d)).length;

  int? get trendPercent {
    if (prevWeekLoad <= 0) return null;
    return ((weekLoad - prevWeekLoad) / prevWeekLoad * 100).round();
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  factory _DashboardData.from(List<WorkoutSessionSummary> sessions) {
    final now = DateTime.now();
    final today = _day(now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final weekDays = [
      for (var i = 0; i < 7; i++) monday.add(Duration(days: i)),
    ];
    final prevMonday = monday.subtract(const Duration(days: 7));

    double weekLoad = 0;
    double prevWeekLoad = 0;
    int weekDuration = 0;
    int weekWorkouts = 0;
    final regionLoad = <MuscleRegion, double>{};
    for (final s in sessions) {
      final d = _day(s.completedAt);
      if (!d.isBefore(monday)) {
        weekLoad += s.totalMliWorkload;
        weekDuration += s.durationSeconds;
        weekWorkouts++;
        s.load.regions.forEach((r, v) {
          regionLoad[r] = (regionLoad[r] ?? 0) + v;
        });
      } else if (!d.isBefore(prevMonday)) {
        // Önceki haftanın aynı gün aralığıyla karşılaştır.
        if (d.difference(prevMonday).inDays <=
            today.difference(monday).inDays) {
          prevWeekLoad += s.totalMliWorkload;
        }
      }
    }

    WorkoutSessionSummary? latest;
    for (final s in sessions) {
      if (latest == null || s.completedAt.isAfter(latest.completedAt)) {
        latest = s;
      }
    }

    return _DashboardData(
      lastSession: latest,
      weekDays: weekDays,
      doneDays: {for (final s in sessions) _day(s.completedAt)},
      today: today,
      streak: calculateStreakFromDates(
        sessions.map((s) => s.completedAt).toList(),
      ),
      weekLoad: weekLoad,
      prevWeekLoad: prevWeekLoad,
      weekDurationSeconds: weekDuration,
      weekWorkouts: weekWorkouts,
      topRegion: _topOf(regionLoad),
    );
  }

  static MuscleRegion? _topOf(Map<MuscleRegion, double> loads) {
    MuscleRegion? best;
    var bestValue = 0.0;
    loads.forEach((r, v) {
      if (v > bestValue) {
        best = r;
        bestValue = v;
      }
    });
    return best;
  }
}

/// Bugünün aktif program gününün 18 kompartımanlı tahmini yük dağılımı.
///
/// Aktif program, Program sekmesindekiyle aynı kuralla (en yeni program)
/// seçilir; bugünün günü, bu hafta bugünden önce tamamlanan seans sayısına
/// göre sıradaki program günüdür. Haftalık gün sayısı dolmuşsa dinlenme günü.
class _TodayPlan {
  const _TodayPlan({
    required this.program,
    required this.day,
    required this.compartmentLoad,
    required this.totalMli,
    this.nextDay,
    this.nextDayLoad = const {},
    this.trainedToday = false,
    this.programDays = 0,
  });

  /// Aktif program (yoksa `null`).
  final CustomProgram? program;

  /// "Antrenmana Başla"nın açacağı gün; Program sekmesinde "Hazır" etiketli
  /// günle aynıdır. Bugün antrenman yapılmadıysa [day] ile aynı gündür.
  final CustomProgramDay? nextDay;
  final Map<MuscleCompartment, double> nextDayLoad;

  /// Bugün en az bir seans tamamlandı.
  final bool trainedToday;

  /// Aktif programın haftalık gün sayısı (program yoksa 0).
  final int programDays;
  final CustomProgramDay? day;

  /// Kompartıman başına tahmini MLI (hareket MLI'ı × kompartıman ağırlığı).
  final Map<MuscleCompartment, double> compartmentLoad;
  final double totalMli;

  bool get hasProgram => program != null;
  bool get isRestDay => day == null;

  /// Hero kartın gösterdiği gün her zaman butonun başlatacağı gündür.
  HomeInsightData get insight {
    final p = program;
    if (p == null) {
      return const HomeInsightData(
        workoutTitle: 'Programını Oluştur',
        workoutFocus: 'Kısa seviye testiyle sana özel planını hazırla',
      );
    }
    final next = nextDay;
    if (next == null) {
      return HomeInsightData(
        workoutTitle: p.name,
        workoutFocus: 'Bu programda henüz antrenman günü yok',
      );
    }
    if (day == null && !trainedToday) {
      return HomeInsightData(
        workoutTitle: 'Dinlenme günü',
        workoutFocus: 'Hazırsan sıradaki: ${next.name} · ${p.name}',
      );
    }
    final regions = <MuscleRegion>[];
    for (final (c, _) in _topOf(nextDayLoad, nextDayLoad.length)) {
      if (!regions.contains(c.region)) regions.add(c.region);
      if (regions.length == 2) break;
    }
    return HomeInsightData(
      tag: trainedToday ? 'Sıradaki antrenman' : 'Bugünün antrenmanı',
      workoutTitle: next.name,
      workoutFocus: regions.isEmpty
          ? '${p.name} · ${next.exercises.length} hareket'
          : '${regions.map((r) => r.label).join(' + ')} · ${p.name}',
    );
  }

  /// En yüksek paya sahip ilk [count] kompartıman ve payları (0–1).
  List<(MuscleCompartment, double)> top(int count) =>
      _topOf(compartmentLoad, count);

  static List<(MuscleCompartment, double)> _topOf(
    Map<MuscleCompartment, double> load,
    int count,
  ) {
    final sum = load.values.fold(0.0, (a, b) => a + b);
    if (sum <= 0) return const [];
    final sorted = load.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in sorted.take(count)) (e.key, e.value / sum)];
  }

  /// Bir program gününün kompartıman yükü ve toplam tahmini MLI'ı.
  static (Map<MuscleCompartment, double>, double) _loadOf(
    CustomProgramDay day,
    ExerciseMliResolver? resolver,
  ) {
    final load = <MuscleCompartment, double>{};
    var total = 0.0;
    if (resolver != null) {
      for (final item in day.exercises) {
        final mli = estimateProgramPreview([item], resolver).totalMli;
        if (mli <= 0) continue;
        total += mli;
        resolver.build(item).compartments.forEach((c, w) {
          load[c] = (load[c] ?? 0) + mli * w;
        });
      }
    }
    return (load, total);
  }

  static _TodayPlan from({
    required List<CustomProgram> programs,
    required int doneBeforeToday,
    required int doneThisWeek,
    required ExerciseMliResolver? resolver,
  }) {
    CustomProgram? active;
    for (final p in programs) {
      if (active == null || p.createdAt.isAfter(active.createdAt)) active = p;
    }
    if (active == null || active.days.isEmpty) {
      return _TodayPlan(
        program: active,
        day: null,
        compartmentLoad: const {},
        totalMli: 0,
      );
    }
    final day = doneBeforeToday < active.days.length
        ? active.days[doneBeforeToday]
        : null;
    final next = nextProgramDay(active, doneThisWeek)!;
    final (load, total) = day == null
        ? (const <MuscleCompartment, double>{}, 0.0)
        : _loadOf(day, resolver);
    return _TodayPlan(
      program: active,
      day: day,
      compartmentLoad: load,
      totalMli: total,
      nextDay: next,
      nextDayLoad: identical(next, day) ? load : _loadOf(next, resolver).$1,
      trainedToday: doneThisWeek > doneBeforeToday,
      programDays: active.days.length,
    );
  }
}

/// Bir bölgenin toparlanma yüzdesi ve durumu (kartla aynı formül).
class _RegionStatus {
  const _RegionStatus(this.region, this.progress, this.ready);

  final MuscleRegion region;
  final double progress;
  final bool ready;

  static _RegionStatus of(
    MuscleRegion region,
    MuscleRecoveryState state,
    DateTime now,
  ) {
    final readyAt = state.regions[region]?.readyAt;
    final ready = readyAt == null || !now.isBefore(readyAt);
    final progress = ready ? 1.0 : state.regionProgressAt(region, now);
    return _RegionStatus(region, progress, ready);
  }
}

const List<String> _weekdayNames = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];
const List<String> _weekdayShort = [
  'Pzt',
  'Sal',
  'Çar',
  'Per',
  'Cum',
  'Cmt',
  'Paz',
];
const List<String> _monthNames = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

class HomeTodayScreen extends ConsumerStatefulWidget {
  const HomeTodayScreen({super.key, this.showBottomNav = true});

  final bool showBottomNav;

  @override
  ConsumerState<HomeTodayScreen> createState() => _HomeTodayScreenState();
}

class _HomeTodayScreenState extends ConsumerState<HomeTodayScreen> {
  /// Hero kartın metni ve tek dokunuşluk aksiyonu.
  (HomeInsightData, String, VoidCallback?) _hero(
    AsyncValue<List<CustomProgram>> programs,
    _TodayPlan plan,
  ) {
    const start = 'Antrenmana Başla';
    void openProgramTab() => Navigator.of(context).pushNamed(AppRoutes.stats);

    if (!programs.hasValue) {
      // Liste okunmadan "program yok" denmez.
      return programs.hasError
          ? (
              const HomeInsightData(
                workoutTitle: 'Program açılamadı',
                workoutFocus: 'Ayrıntı için Program sekmesine bak',
              ),
              'Programı Aç',
              openProgramTab,
            )
          : (
              const HomeInsightData(
                workoutTitle: 'Programın yükleniyor',
                workoutFocus: 'Birazdan hazır',
              ),
              start,
              null,
            );
    }
    final program = plan.program;
    final day = plan.nextDay;
    if (program == null) {
      return (
        plan.insight,
        'Programını Oluştur',
        () => showLevelTestSheet(context),
      );
    }
    if (day == null) return (plan.insight, 'Programı Aç', openProgramTab);
    return (
      plan.insight,
      day.exercises.isEmpty ? 'Hareket Ekle' : start,
      () => startProgramDay(context, program, day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions =
        ref.watch(workoutHistoryProvider).valueOrNull ??
        const <WorkoutSessionSummary>[];
    final recovery =
        ref.watch(muscleRecoveryProvider).valueOrNull ??
        const MuscleRecoveryState();
    final programs = ref.watch(customProgramProvider);
    final resolver = ref.watch(exerciseMliResolverProvider).valueOrNull;
    final data = _DashboardData.from(sessions);
    final plan = _TodayPlan.from(
      programs: programs.valueOrNull ?? const <CustomProgram>[],
      doneBeforeToday: data.doneBeforeToday,
      doneThisWeek: data.activeDays,
      resolver: resolver,
    );
    final (heroInsight, heroLabel, heroAction) = _hero(programs, plan);
    final now = DateTime.now();
    final statuses = [
      for (final r in MuscleRegion.values) _RegionStatus.of(r, recovery, now),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xl,
            AppSpace.page,
            AppSpace.section * 2,
          ),
          children: [
            _DashboardHeader(today: data.today, name: ref.watch(currentUserFirstNameProvider)),
            const SizedBox(height: AppSpace.md),
            Align(
              alignment: Alignment.centerLeft,
              child: RankChip(
                key: const ValueKey('home-rank'),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.userProfile),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            _TodayCard(
              workout: heroInsight,
              statuses: statuses,
              actionLabel: heroLabel,
              onAction: heroAction,
            ),
            const SizedBox(height: AppSpace.md),
            _SummaryStrip(
              data: data,
              statuses: statuses,
              weeklyTarget: plan.programDays > 0 ? plan.programDays : 3,
            ),
            const ReferenceNote(
              kRecoveryReferenceNote,
              key: ValueKey('home-recovery-reference-note'),
              padding: EdgeInsets.fromLTRB(4, AppSpace.md, 4, 0),
            ),
            const SizedBox(height: AppSpace.xl),
            _AnalysisCard(data: data),
            const SizedBox(height: AppSpace.xl),
            _TargetMuscleCard(plan: plan),
            const SizedBox(height: AppSpace.xl),
            _LastWorkoutCard(session: data.lastSession, today: data.today),
          ],
        ),
      ),
      bottomNavigationBar: widget.showBottomNav
          ? const AppBottomNav(selectedIndex: 0)
          : null,
    );
  }
}

/// Modern üst şerit: avatar + selamlama solda, kompakt Koç Asistanı ve tema
/// aksiyonu sağda.
class _DashboardHeader extends ConsumerWidget {
  const _DashboardHeader({required this.today, required this.name});

  final DateTime today;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateLabel =
        '${_weekdayShort[today.weekday - 1]} · ${today.day} ${_monthNames[today.month - 1]}';
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.heroSurface,
            border: Border.all(color: AppColors.hairline, width: 2),
          ),
          child: Text(
            trUpper(name.characters.first),
            style: AppText.metricS.copyWith(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.onHero,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trUpper(dateLabel),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.sectionLabel.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Merhaba $name',
                  key: const ValueKey('home-greeting'),
                  maxLines: 1,
                  style: AppText.pageTitle.copyWith(fontSize: 25),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        GhostButton(
          key: const ValueKey('home-coach-assistant'),
          label: 'Koç Asistanı',
          icon: Icons.forum_outlined,
          height: 36,
          backgroundColor: AppColors.tint(AppColors.brandTeal),
          borderColor: AppColors.brandTeal.withValues(alpha: 0.35),
          iconColor: AppColors.brandTeal,
          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.coachChat),
        ),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: isDark ? 'Açık temaya geç' : 'Koyu temaya geç',
          excludeSemantics: true,
          child: Material(
            color: AppColors.surface,
            shape: CircleBorder(
              side: BorderSide(
                color: AppColors.hairline,
                width: AppSpace.hairline,
              ),
            ),
            child: InkWell(
              key: const ValueKey('home-theme-toggle'),
              customBorder: const CircleBorder(),
              onTap: () =>
                  ref.read(themeModeProvider.notifier).setDark(!isDark),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  size: 18,
                  color: AppColors.textHigh,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hero başlığı (en fazla 2 satır). En uzun kelime dar ekranda satıra
/// sığmıyorsa kelime ortadan bölünmesin diye yazı o oranda küçülür.
class _HeroTitle extends StatelessWidget {
  const _HeroTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final style = AppText.heroTitle.copyWith(color: AppColors.onHero);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            // Her kelime ayrı satırda: genişlik en uzun kelimenindir.
            text: title.replaceAll(' ', '\n'),
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final longest = painter.width + 1;
        painter.dispose();
        final scale = (constraints.maxWidth / longest).clamp(0.7, 1.0);
        return Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(fontSize: style.fontSize! * scale),
        );
      },
    );
  }
}

/// "Bugünün Antrenmanı" — iki temada da obsidyen, yüksek kontrastlı hero kart:
/// beyaz Barlow başlık, sağda canlı segmentli toparlanma halkası ve tam
/// genişlikte enerji gradyanlı "Antrenmana Başla" butonu.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.workout,
    required this.statuses,
    required this.actionLabel,
    required this.onAction,
  });

  final HomeInsightData workout;
  final List<_RegionStatus> statuses;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final recovering = statuses.where((s) => !s.ready).toList()
      ..sort((a, b) => a.progress.compareTo(b.progress));
    final mostFatigued = recovering.isEmpty ? null : recovering.first;
    final readiness = statuses.isEmpty
        ? 1.0
        : statuses.fold<double>(0, (a, s) => a + s.progress) / statuses.length;
    final readinessStatus = RecoveryReadiness.fromProgress(readiness);
    final statusColor = readinessStatus.color;
    final percent = (readiness * 100).round();

    final radius = BorderRadius.circular(AppRadius.card + 8);
    return DecoratedBox(
      key: const ValueKey('home-hero-card'),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.heroSurface, AppColors.heroSurfaceEnd],
        ),
        border: Border.all(
          color: AppColors.heroBorder,
          width: AppSpace.hairline,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.isDark
                ? AppColors.shadow
                : AppColors.heroSurface.withValues(alpha: 0.28),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // Toparlanma durumuna göre üst köşe ışıltısı (Hazır/Kısmi/Dinlenme).
            Positioned(
              top: -140,
              right: -120,
              width: 320,
              height: 320,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const ValueKey('home-readiness-glow'),
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        statusColor.withValues(alpha: 0.30),
                        statusColor.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Alt köşeden sızan enerji tonu.
            Positioned(
              bottom: -150,
              left: -110,
              width: 300,
              height: 300,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        AppColors.energyStart.withValues(alpha: 0.18),
                        AppColors.energyStart.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xxl,
                AppSpace.xxl,
                AppSpace.xxl,
                AppSpace.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _HeroTag(
                              label: trUpper(workout.tag),
                              color: AppColors.energyEnd,
                            ),
                            const SizedBox(height: AppSpace.md),
                            _HeroTitle(workout.workoutTitle),
                            const SizedBox(height: 6),
                            Text(
                              workout.workoutFocus,
                              style: AppText.body.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.onHeroMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Semantics(
                        label: 'Hazırlık yüzde $percent, '
                            '${readinessStatus.label}',
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SegmentedRing(
                              value: readiness,
                              size: 96,
                              strokeWidth: 7,
                              segments: 24,
                              gapDegrees: 4,
                              color: statusColor,
                              trackColor: AppColors.heroTrack,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '%$percent',
                                    style: AppText.metricM.copyWith(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onHero,
                                      height: 1,
                                    ),
                                  ),
                                  Text(
                                    trUpper('hazır'),
                                    style: AppText.sectionLabel.copyWith(
                                      fontSize: 10,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpace.sm),
                            SizedBox(
                              width: 104,
                              child: Text(
                                readinessStatus.label,
                                key: const ValueKey('home-readiness-status'),
                                textAlign: TextAlign.center,
                                style: AppText.caption.copyWith(
                                  fontSize: 11.5,
                                  color: statusColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (mostFatigued != null) ...[
                    const SizedBox(height: AppSpace.md),
                    _HeroFatigueChip(status: mostFatigued),
                  ],
                  const SizedBox(height: AppSpace.xl),
                  EnergyButton(
                    key: const ValueKey('home-start-workout'),
                    label: actionLabel,
                    onPressed: onAction,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hero kart üzerindeki küçük, renkli noktalı Barlow etiket.
class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: AppSpace.sm),
        Text(
          label,
          style: AppText.sectionLabel.copyWith(color: AppColors.onHeroMuted),
        ),
      ],
    );
  }
}

/// En yorgun bölgenin hero kart üzerindeki yarı saydam hap etiketi.
class _HeroFatigueChip extends StatelessWidget {
  const _HeroFatigueChip({required this.status});

  final _RegionStatus status;

  @override
  Widget build(BuildContext context) {
    final color = RecoveryReadiness.fromProgress(status.progress).color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.onHero.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.onHero.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusDot(color: color),
          const SizedBox(width: 6),
          Text(
            '${status.region.label} toparlanıyor · '
            '%${(status.progress * 100).round()}',
            style: AppText.caption.copyWith(
              color: AppColors.onHero,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hero kartın altındaki 3'lü kompakt özet şeridi: Son Yük (MLI),
/// Bölge Hazır ve Haftalık Görev (+ seri).
class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.data,
    required this.statuses,
    required this.weeklyTarget,
  });

  final _DashboardData data;
  final List<_RegionStatus> statuses;
  final int weeklyTarget;

  @override
  Widget build(BuildContext context) {
    // "Antrenmana Hazır" (%80+) bölge sayısı.
    final readyCount = statuses
        .where(
          (s) =>
              RecoveryReadiness.fromProgress(s.progress) ==
              RecoveryReadiness.ready,
        )
        .length;
    final lastLoad = data.lastLoad;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              key: const ValueKey('home-stat-last-load'),
              icon: Icons.bolt_outlined,
              color: AppColors.brandCoral,
              value: lastLoad == null ? '—' : lastLoad.round().toString(),
              unit: lastLoad == null ? null : 'MLI',
              label: 'Son yük',
            ),
          ),
          const SizedBox(width: AppSpace.sm + 2),
          Expanded(
            child: _StatTile(
              key: const ValueKey('home-stat-ready'),
              icon: Icons.accessibility_new_outlined,
              color: AppColors.brandEmerald,
              value: '$readyCount',
              unit: '/${statuses.length}',
              label: 'Bölge hazır',
              valueColor: readyCount == statuses.length
                  ? AppColors.emerald
                  : null,
            ),
          ),
          const SizedBox(width: AppSpace.sm + 2),
          Expanded(
            child: _StatTile(
              key: const ValueKey('home-stat-weekly'),
              icon: Icons.local_fire_department_outlined,
              color: AppColors.brandAmber,
              value: '${data.activeDays}',
              unit: '/$weeklyTarget',
              label: 'Haftalık görev',
              badge: data.streak > 0 ? '${data.streak} gün seri' : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    this.unit,
    this.valueColor,
    this.badge,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String? unit;
  final String label;
  final Color? valueColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      radius: AppRadius.card + 2,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintedIconBox(
            icon: icon,
            color: color,
            size: 30,
            iconSize: 17,
            radius: 9,
          ),
          const SizedBox(height: AppSpace.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: AppText.metricM.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: valueColor,
                    ),
                  ),
                  if (unit != null)
                    TextSpan(
                      text: unit == 'MLI' ? ' $unit' : unit,
                      style: AppText.unit,
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: AppText.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textMid,
              ),
            ),
          ),
          if (badge != null) ...[
            const SizedBox(height: 2),
            Text(
              badge!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ana ekrandaki kompakt analiz özeti; dokununca tam Analiz ekranı açılır.
class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.data});

  final _DashboardData data;

  @override
  Widget build(BuildContext context) {
    final trend = data.weekWorkouts == 0 ? null : data.trendPercent;
    final top = data.topRegion;
    return AppSurface(
      key: const ValueKey('home-analysis-card'),
      radius: AppRadius.card + 4,
      padding: const EdgeInsets.all(AppSpace.xxl),
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.analytics),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(trUpper('Analiz'), style: AppText.sectionLabel),
              ),
              Text(
                'Detaylı Analiz',
                style: AppText.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 15,
                color: AppColors.textHigh,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            trend == null
                ? 'Bu hafta'
                : 'Bu hafta  ·  ${trend >= 0 ? '+' : '−'}%${trend.abs()} yük',
            style: AppText.caption.copyWith(
              color: trend != null && trend >= 0
                  ? AppColors.emerald
                  : AppColors.textMid,
              fontWeight: trend == null ? null : FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          _WeekDayStrip(data: data),
          const SizedBox(height: AppSpace.xl),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MetricValue(
                    value: data.weekLoad.round().toString(),
                    unit: 'MLI',
                    label: 'Haftalık yük',
                  ),
                ),
                const Hairline.vertical(),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: MetricValue(
                    value: '${data.weekWorkouts}',
                    label: 'Antrenman',
                  ),
                ),
                const Hairline.vertical(),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        top?.label ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.metricS.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 4),
                      Text('Öne çıkan kas', style: AppText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const List<String> _weekdayInitials = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];

/// Pzt–Paz kompakt gün şeridi: antrenman yapılan günler dolu (ilerleme
/// rengi), bugün belirgin kenarlıklı.
class _WeekDayStrip extends StatelessWidget {
  const _WeekDayStrip({required this.data});

  final _DashboardData data;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey('home-week-strip'),
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Center(
              child: _DayDot(
                label: _weekdayInitials[i],
                done: data.doneDays.contains(data.weekDays[i]),
                isToday: data.weekDays[i] == data.today,
                semanticLabel: _weekdayNames[i],
              ),
            ),
          ),
      ],
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.label,
    required this.done,
    required this.isToday,
    required this.semanticLabel,
  });

  final String label;
  final bool done;
  final bool isToday;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final border = isToday
        ? Border.all(color: AppColors.textHigh, width: 1.5)
        : done
        ? null
        : Border.all(color: AppColors.hairline, width: 1);
    return Semantics(
      label:
          '$semanticLabel${done ? ', antrenman tamamlandı' : ''}${isToday ? ', bugün' : ''}',
      excludeSemantics: true,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.ring : null,
          border: border,
        ),
        child: Text(
          label,
          style: AppText.caption.copyWith(
            fontSize: 11,
            fontWeight: isToday || done ? FontWeight.w700 : FontWeight.w500,
            color: done
                ? AppColors.onAccent
                : isToday
                ? AppColors.textHigh
                : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Bugünün aktif program gününün hedef kas dağılımı ve tahmini MLI yükü.
class _TargetMuscleCard extends StatelessWidget {
  const _TargetMuscleCard({required this.plan});

  final _TodayPlan plan;

  @override
  Widget build(BuildContext context) {
    final top = plan.top(3);
    final rest = plan.isRestDay;
    return AppSurface(
      key: const ValueKey('home-target-muscle-card'),
      radius: AppRadius.card + 4,
      padding: const EdgeInsets.all(AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trUpper('Bugünün hedef kas dağılımı'),
            style: AppText.sectionLabel,
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnatomicalMuscleMap(
                intensities: rest ? const {} : plan.compartmentLoad,
                height: 150,
                spacing: 6,
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: rest
                    ? _RestDayInfo(hasProgram: plan.hasProgram)
                    : _TopCompartments(top: top, totalMli: plan.totalMli),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RestDayInfo extends StatelessWidget {
  const _RestDayInfo({required this.hasProgram});

  final bool hasProgram;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aktif toparlanma günü — tüm kaslar dinleniyor',
          style: AppText.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          hasProgram
              ? 'Bu haftanın program günleri tamamlandı.'
              : 'Program oluşturduğunda günün hedef kasları burada görünür.',
          style: AppText.caption,
        ),
      ],
    );
  }
}

class _TopCompartments extends StatelessWidget {
  const _TopCompartments({required this.top, required this.totalMli});

  final List<(MuscleCompartment, double)> top;
  final double totalMli;

  @override
  Widget build(BuildContext context) {
    if (top.isEmpty) {
      return Text('Yük hesaplanıyor…', style: AppText.caption);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (compartment, share) in top) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  compartment.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(
                '%${(share * 100).round()}',
                style: AppText.metricS.copyWith(fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SegmentedBar(
            value: share,
            segments: 10,
            height: 3,
            color: AppColors.activation,
          ),
          const SizedBox(height: AppSpace.md),
        ],
        const Hairline(),
        const SizedBox(height: AppSpace.md),
        MetricValue(
          value: totalMli.round().toString(),
          unit: 'MLI',
          label: 'Tahmini seans yükü',
        ),
      ],
    );
  }
}

/// En son tamamlanan seansın tek satırlık özeti; Antrenman Geçmişi'ni açar.
class _LastWorkoutCard extends StatelessWidget {
  const _LastWorkoutCard({required this.session, required this.today});

  final WorkoutSessionSummary? session;
  final DateTime today;

  static String _title(WorkoutSessionSummary s) {
    final names = s.exercisesDone;
    if (names.isEmpty) return 'Antrenman seansı';
    if (names.length == 1) return names.first;
    return '${names.first} +${names.length - 1}';
  }

  String _relative(DateTime dt) {
    final diff = today
        .difference(DateTime(dt.year, dt.month, dt.day))
        .inDays;
    if (diff <= 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    if (diff < 7) return '$diff gün önce';
    if (diff < 30) return '${diff ~/ 7} hafta önce';
    return '${diff ~/ 30} ay önce';
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    return AppSurface(
      key: const ValueKey('home-last-workout-card'),
      radius: AppRadius.card + 4,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xl,
        vertical: AppSpace.lg,
      ),
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.workoutHistory),
      child: Row(
        children: [
          Icon(Icons.history_outlined, size: 20, color: AppColors.textMid),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trUpper('Son antrenman'), style: AppText.sectionLabel),
                const SizedBox(height: 4),
                Text(
                  s == null
                      ? 'Henüz tamamlanmış seans yok'
                      : '${_title(s)} · ${_relative(s.completedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: s == null ? AppColors.textMid : null,
                  ),
                ),
              ],
            ),
          ),
          if (s != null) ...[
            const SizedBox(width: AppSpace.md),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: s.totalMliWorkload.round().toString(),
                    style: AppText.metricS.copyWith(fontSize: 16),
                  ),
                  TextSpan(text: ' MLI', style: AppText.unit),
                ],
              ),
            ),
          ],
          const SizedBox(width: AppSpace.sm),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.selectedIndex,
    this.onItemSelected,
  });

  final int selectedIndex;
  final ValueChanged<int>? onItemSelected;

  void _go(BuildContext context, int index, String route) {
    if (onItemSelected != null) {
      onItemSelected?.call(index);
      return;
    }
    Navigator.of(context).pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_outlined, 'Ana Sayfa', AppRoutes.home),
      (Icons.fitness_center_outlined, 'Hareketler', AppRoutes.workoutLibrary),
      (Icons.calendar_today_outlined, 'Program', AppRoutes.stats),
      (Icons.person_outline_rounded, 'Profil', AppRoutes.userProfile),
    ];
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(color: AppColors.hairline, width: AppSpace.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm,
            vertical: 6,
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: AppBottomNavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    selected: selectedIndex == i,
                    onTap: selectedIndex == i
                        ? null
                        : () => _go(context, i, items[i].$3),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppBottomNavItem extends StatelessWidget {
  const AppBottomNavItem({
    super.key,
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Padding(
        // Hap vurgusunun dikey payı iç boşluktan düşülür; yükseklik değişmez.
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.tint(AppColors.navHighlight)
                    : AppColors.navHighlight.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                icon,
                size: 22,
                color: selected ? AppColors.navHighlight : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppText.caption.copyWith(
                fontSize: 11,
                color: selected ? AppColors.textHigh : AppColors.textMuted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
