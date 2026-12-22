// lib/presentation/screens/streak_details_screen.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/core/utils/duration_format.dart';
import 'package:calisthenics_app/domain/services/streak_stats.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/user_profile_screen.dart'
    show relativeDayLabel;
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

const List<String> _weekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const List<String> _months = [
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
const int _recentCount = 5;

/// Kayıtlı antrenmanlardan hesaplanan seri, aktif gün takvimi ve son seanslar.
class StreakDetailsScreen extends ConsumerWidget {
  const StreakDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workouts = ref.watch(recordedWorkoutsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Seri')),
      body: SafeArea(
        child: workouts.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _LoadError(
            onRetry: () {
              ref.invalidate(workoutHistoryProvider);
              ref.invalidate(localWorkoutsProvider);
            },
          ),
          data: (items) => _StreakBody(workouts: items),
        ),
      ),
    );
  }
}

class _StreakBody extends StatelessWidget {
  const _StreakBody({required this.workouts});

  /// En yeni önce.
  final List<RecordedWorkout> workouts;

  String _statusText(StreakStats stats) {
    if (stats.isEmpty) return 'Kayıtlı antrenman yok.';
    if (stats.current == 0) {
      final last = relativeDayLabel(workouts.first.completedAt);
      return 'Son antrenman: $last. Sonraki antrenman yeni seriyi başlatır.';
    }
    return stats.trainedToday
        ? 'Bugünün antrenmanı kayıtlı.'
        : 'Bugün antrenman yaparsan seri sürer.';
  }

  @override
  Widget build(BuildContext context) {
    final stats = StreakStats.fromDates(workouts.map((w) => w.completedAt));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.lg,
        AppSpace.page,
        AppSpace.xxl,
      ),
      children: [
        AppSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Güncel seri'),
              const SizedBox(height: AppSpace.md),
              MetricValue(
                key: const ValueKey('streak-current'),
                value: '${stats.current}',
                unit: 'gün',
                style: AppText.metricXL,
                valueColor: stats.current > 0 ? AppColors.streak : null,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(_statusText(stats), style: AppText.bodyMuted),
              const SizedBox(height: AppSpace.xl),
              const Hairline(),
              const SizedBox(height: AppSpace.xl),
              Row(
                children: [
                  Expanded(
                    child: MetricValue(
                      key: const ValueKey('streak-longest'),
                      value: '${stats.longest}',
                      unit: 'gün',
                      label: 'En uzun seri',
                    ),
                  ),
                  const Hairline.vertical(length: 40),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: MetricValue(
                      key: const ValueKey('streak-last30'),
                      value: '${stats.activeLast30}',
                      unit: 'gün',
                      label: 'Son 30 gün',
                    ),
                  ),
                  const Hairline.vertical(length: 40),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: MetricValue(
                      key: const ValueKey('streak-total-days'),
                      value: '${stats.activeDays.length}',
                      unit: 'gün',
                      label: 'Toplam aktif',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.section),
        if (stats.isEmpty)
          const _EmptyHistory()
        else ...[
          _ActivityCalendar(stats: stats),
          const SizedBox(height: AppSpace.section),
          const SectionHeader('Son antrenmanlar'),
          const SizedBox(height: AppSpace.md),
          _RecentWorkouts(workouts: workouts.take(_recentCount).toList()),
        ],
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('streak-empty'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Henüz antrenman yok', style: AppText.cardTitle),
        const SizedBox(height: AppSpace.sm),
        Text(
          'İlk antrenmanını bitirdiğinde seri ve aktif gün takvimi burada '
          'görünür.',
          style: AppText.bodyMuted,
        ),
        const SizedBox(height: AppSpace.xl),
        PrimaryButton(
          label: 'Antrenman Seç',
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.workoutLibrary),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Antrenman geçmişi yüklenemedi', style: AppText.cardTitle),
            const SizedBox(height: AppSpace.lg),
            GhostButton(label: 'Tekrar Dene', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}

/// Aktif günlerin ay takvimi; ilk kayıtlı aydan bu aya kadar gezilir.
class _ActivityCalendar extends StatefulWidget {
  const _ActivityCalendar({required this.stats});

  final StreakStats stats;

  @override
  State<_ActivityCalendar> createState() => _ActivityCalendarState();
}

class _ActivityCalendarState extends State<_ActivityCalendar> {
  /// Bu aydan kaç ay geride (0 = bu ay).
  int _monthsBack = 0;

  @override
  Widget build(BuildContext context) {
    final stats = widget.stats;
    final today = stats.today;
    final first = stats.activeDays.reduce((a, b) => a.isBefore(b) ? a : b);
    final maxBack = math.max(
      0,
      (today.year - first.year) * 12 + today.month - first.month,
    );
    final month = DateTime(today.year, today.month - _monthsBack);
    final leading = month.weekday - 1;
    final dayCount = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((leading + dayCount) / 7).ceil();

    return Column(
      key: const ValueKey('streak-calendar'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          'Aktif günler',
          trailing: Text(
            '${stats.activeInMonth(month)} gün',
            key: const ValueKey('streak-month-count'),
            style: AppText.unit,
          ),
        ),
        const SizedBox(height: AppSpace.md),
        AppSurface(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_months[month.month - 1]} ${month.year}',
                      style: AppText.cardTitle,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Önceki ay',
                    onPressed: _monthsBack < maxBack
                        ? () => setState(() => _monthsBack++)
                        : null,
                    icon: const Icon(Icons.chevron_left_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Sonraki ay',
                    onPressed: _monthsBack > 0
                        ? () => setState(() => _monthsBack--)
                        : null,
                    icon: const Icon(Icons.chevron_right_outlined, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Row(
                children: [
                  for (final label in _weekdays)
                    Expanded(
                      child: Center(child: Text(label, style: AppText.caption)),
                    ),
                ],
              ),
              for (var week = 0; week < weeks; week++)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Center(
                            child: _dayCell(
                              month,
                              week * 7 + i - leading + 1,
                              dayCount,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dayCell(DateTime month, int day, int dayCount) {
    if (day < 1 || day > dayCount) return const SizedBox(height: 32);
    final date = DateTime(month.year, month.month, day);
    return _CalendarDay(
      date: date,
      active: widget.stats.activeDays.contains(date),
      isToday: date == widget.stats.today,
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.active,
    required this.isToday,
  });

  final DateTime date;
  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          '${date.day} ${_months[date.month - 1]}'
          '${active ? ', antrenman yapıldı' : ''}${isToday ? ', bugün' : ''}',
      excludeSemantics: true,
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? AppColors.ring : null,
          border: isToday
              ? Border.all(color: AppColors.textHigh, width: 1.5)
              : null,
        ),
        child: Text(
          '${date.day}',
          style: AppText.caption.copyWith(
            fontFeatures: AppText.tabular,
            fontWeight: active || isToday ? FontWeight.w700 : FontWeight.w500,
            color: active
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

class _RecentWorkouts extends StatelessWidget {
  const _RecentWorkouts({required this.workouts});

  final List<RecordedWorkout> workouts;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      child: Column(
        children: [
          for (var i = 0; i < workouts.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                child: Hairline(),
              ),
            _WorkoutRow(workout: workouts[i]),
          ],
        ],
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.workout});

  final RecordedWorkout workout;

  @override
  Widget build(BuildContext context) {
    final name = workout.name ?? '';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? 'Antrenman' : name,
                style: AppText.body,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                formatDurationLabel(Duration(seconds: workout.durationSeconds)),
                style: AppText.caption.copyWith(fontFeatures: AppText.tabular),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Text(
          relativeDayLabel(workout.completedAt),
          style: AppText.caption.copyWith(fontFeatures: AppText.tabular),
        ),
      ],
    );
  }
}
