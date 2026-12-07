// lib/presentation/screens/athlete_profile_screen.dart

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/data/services/auth_service.dart';
import 'package:calisthenics_app/data/services/firestore_service.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:calisthenics_app/presentation/providers/body_measurements_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/body_measurement_sheet.dart';

/// Sporcu profili: gerçek profil (SharedPreferences) ve antrenman geçmişi
/// (`workoutHistoryProvider`) verisinden yalnızca Ölçümler ve Rozetler.
/// Vücut ölçüleri (boy, kilo, hedef kilo, çevre ölçüleri, cinsiyet, doğum
/// tarihi) burada düzenlenir; Profil ekranıyla aynı `SharedPreferences`
/// anahtarlarına ve Firestore profil alanlarına yazılır.
class AthleteProfileScreen extends ConsumerStatefulWidget {
  const AthleteProfileScreen({super.key});

  @override
  ConsumerState<AthleteProfileScreen> createState() =>
      _AthleteProfileScreenState();
}

class _AthleteProfileScreenState extends ConsumerState<AthleteProfileScreen> {
  // Profil ekranıyla aynı anahtarlar ve varsayılanlar.
  static const String _heightKey = 'profile_height_cm';
  static const String _weightKey = 'profile_weight_kg';
  static const String _goalWeightKey = 'profile_goal_weight_kg';
  static const String _birthDateKey = 'profile_birth_date';
  static const String _genderKey = 'profile_gender';
  static const List<String> _genders = [
    'Kadın',
    'Erkek',
    'Belirtmek istemiyorum',
  ];

  double _heightCm = 175.0;
  double _weightKg = 70.0;
  double _goalWeightKg = 68.0;
  String _gender = 'Belirtilmedi';
  DateTime? _birthDate;

  @override
  void initState() {
    super.initState();
    _loadBodyMetrics();
  }

  Future<void> _loadBodyMetrics() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final height = prefs.getDouble(_heightKey);
      final weight = prefs.getDouble(_weightKey);
      final goal = prefs.getDouble(_goalWeightKey);
      final birthIso = prefs.getString(_birthDateKey);
      final gender = prefs.getString(_genderKey);
      if (!mounted) return;
      setState(() {
        _gender = gender ?? _gender;
        _heightCm = height ?? _heightCm;
        _weightKg = weight ?? _weightKg;
        _goalWeightKg = goal ?? _goalWeightKg;
        _birthDate = birthIso != null ? DateTime.tryParse(birthIso) : null;
      });
    } catch (_) {}
  }

  /// Değişen alanı yerelde kalıcı yazar ve Firestore profil belgesine
  /// birleştirir (Profil ekranıyla aynı alan adları).
  Future<void> _persist({
    required Future<void> Function(SharedPreferences prefs) local,
    required Map<String, dynamic> remote,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await local(prefs);
    } catch (_) {
      // Yazma hatası: değer bu oturum için bellekte kalır.
    }
    try {
      await ref.read(firestoreServiceProvider).syncUserProfile(remote);
    } catch (_) {
      // Ağ veya Firestore hatasında yerel veri korunur.
    }
  }

  Future<void> _editNumber({
    required String title,
    required String unit,
    required double current,
    required double min,
    required double max,
    required String prefsKey,
    required String firestoreKey,
    required void Function(double value) apply,
  }) async {
    final result = await showNumberEditSheet(
      context,
      title: title,
      unit: unit,
      initial: current,
      min: min,
      max: max,
    );
    final value = result?.value;
    if (value == null || !mounted) return;
    setState(() => apply(value));
    await _persist(
      local: (prefs) => prefs.setDouble(prefsKey, value),
      remote: {firestoreKey: value},
    );
  }

  Future<void> _editGender() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Cinsiyet',
                style: AppText.body.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final g in _genders)
              ListTile(
                title: Text(g, style: AppText.body),
                trailing: g == _gender
                    ? Icon(Icons.check_rounded, color: AppColors.textHigh)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(g),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _gender = selected);
    await _persist(
      local: (prefs) => prefs.setString(_genderKey, selected),
      remote: {'gender': selected},
    );
  }

  Future<void> _editBirthDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1950, 1, 1),
      lastDate: now,
      helpText: 'Doğum tarihi seç',
      cancelText: 'İptal',
      confirmText: 'Kaydet',
    );
    if (selected == null || !mounted) return;
    setState(() => _birthDate = selected);
    await _persist(
      local: (prefs) =>
          prefs.setString(_birthDateKey, selected.toIso8601String()),
      remote: {'birthDate': selected.toIso8601String()},
    );
  }

  static String _num(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Firebase başlatılmamışsa (ör. test/çevrimdışı ilk açılış) `null`.
  User? _currentUserOrNull() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  int? get _age {
    final birth = _birthDate;
    if (birth == null) return null;
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age < 0 ? null : age;
  }

  static String _level(int totalWorkouts) {
    if (totalWorkouts >= 60) return 'İleri Seviye';
    if (totalWorkouts >= 15) return 'Orta Seviye';
    return 'Başlangıç Seviyesi';
  }

  static String _kg(double v) => '${v.toStringAsFixed(1)} kg';

  @override
  Widget build(BuildContext context) {
    final authUser =
        ref.watch(authUserProvider).valueOrNull ?? _currentUserOrNull();
    final isGoogleLinked =
        authUser?.providerData.any((p) => p.providerId == 'google.com') ??
        false;
    final name =
        (isGoogleLinked && (authUser?.displayName?.trim().isNotEmpty ?? false))
        ? authUser!.displayName!.trim()
        : 'Sporcu';

    final sessions =
        ref.watch(workoutHistoryProvider).valueOrNull ??
        const <WorkoutSessionSummary>[];
    final totalWorkouts = sessions.length;
    final streak = calculateStreakFromDates(
      sessions.map((s) => s.completedAt).toList(),
    );
    final age = _age;
    final measurements = ref.watch(bodyMeasurementsProvider);

    final heightM = _heightCm / 100;
    final bmi = heightM > 0 ? _weightKg / (heightM * heightM) : 0.0;
    final diff = _weightKg - _goalWeightKg;
    final diffLabel = diff.abs() < 0.05
        ? 'Hedefte'
        : '${diff > 0 ? '−' : '+'}${diff.abs().toStringAsFixed(1)} kg';

    final badges = [
      _BadgeItemData(
        label: 'İlk antrenman',
        icon: Icons.flag_outlined,
        earned: totalWorkouts >= 1,
      ),
      _BadgeItemData(
        label: '10 antrenman',
        icon: Icons.fitness_center_outlined,
        earned: totalWorkouts >= 10,
      ),
      _BadgeItemData(
        label: '50 antrenman',
        icon: Icons.military_tech_outlined,
        earned: totalWorkouts >= 50,
      ),
      _BadgeItemData(
        label: '100 antrenman',
        icon: Icons.emoji_events_outlined,
        earned: totalWorkouts >= 100,
      ),
      _BadgeItemData(
        label: '7 gün seri',
        icon: Icons.local_fire_department_outlined,
        earned: streak >= 7,
      ),
      _BadgeItemData(
        label: '30 gün seri',
        icon: Icons.workspace_premium_outlined,
        earned: streak >= 30,
      ),
    ];
    final earnedCount = badges.where((b) => b.earned).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Atlet Profili')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 24.0),
        children: [
          _ProfileHeaderCard(
            name: name,
            level: _level(totalWorkouts),
            workouts: totalWorkouts,
            weight: _kg(_weightKg),
            height: '${_heightCm.round()} cm',
            age: age?.toString(),
          ),
          const SizedBox(height: 16.0),
          _SectionCard(
            key: const ValueKey('athlete-measurements'),
            title: 'Ölçümler',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MetricGridCard(
                  items: [
                    _MetricItemData(
                      label: 'Vücut kitle indeksi',
                      value: bmi.toStringAsFixed(1),
                    ),
                    _MetricItemData(label: 'Hedefe kalan', value: diffLabel),
                  ],
                ),
                const SizedBox(height: 12.0),
                _EditList(
                  rows: [
                    _EditRowData(
                      key: const ValueKey('athlete-edit-height'),
                      label: 'Boy',
                      value: '${_num(_heightCm)} cm',
                      onTap: () => _editNumber(
                        title: 'Boy',
                        unit: 'cm',
                        current: _heightCm,
                        min: PhysiologicalLimits.heightCm.min,
                        max: PhysiologicalLimits.heightCm.max,
                        prefsKey: _heightKey,
                        firestoreKey: 'heightCm',
                        apply: (v) => _heightCm = v,
                      ),
                    ),
                    _EditRowData(
                      key: const ValueKey('athlete-edit-weight'),
                      label: 'Kilo',
                      value: _kg(_weightKg),
                      onTap: () => _editNumber(
                        title: 'Kilo',
                        unit: 'kg',
                        current: _weightKg,
                        min: PhysiologicalLimits.bodyWeightKg.min,
                        max: PhysiologicalLimits.bodyWeightKg.max,
                        prefsKey: _weightKey,
                        firestoreKey: 'weightKg',
                        apply: (v) => _weightKg = v,
                      ),
                    ),
                    _EditRowData(
                      key: const ValueKey('athlete-edit-goal-weight'),
                      label: 'Hedef kilo',
                      value: _kg(_goalWeightKg),
                      onTap: () => _editNumber(
                        title: 'Hedef kilo',
                        unit: 'kg',
                        current: _goalWeightKg,
                        min: PhysiologicalLimits.bodyWeightKg.min,
                        max: PhysiologicalLimits.bodyWeightKg.max,
                        prefsKey: _goalWeightKey,
                        firestoreKey: 'goalWeightKg',
                        apply: (v) => _goalWeightKg = v,
                      ),
                    ),
                    for (final m in BodyMeasurement.values)
                      _EditRowData(
                        key: ValueKey('athlete-measurement-${m.name}'),
                        label: m.label,
                        value: formatMeasurement(measurements[m]),
                        onTap: () => showBodyMeasurementSheet(context, ref, m),
                      ),
                    _EditRowData(
                      key: const ValueKey('athlete-edit-gender'),
                      label: 'Cinsiyet',
                      value: _gender,
                      onTap: _editGender,
                    ),
                    _EditRowData(
                      key: const ValueKey('athlete-edit-birth-date'),
                      label: 'Doğum tarihi',
                      value: _birthDate == null
                          ? 'Seçilmedi'
                          : '${_date(_birthDate!)} · $age yaş',
                      onTap: _editBirthDate,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16.0),
          _SectionCard(
            key: const ValueKey('athlete-badges'),
            title: 'Rozetler',
            trailing: '$earnedCount/${badges.length}',
            child: _BadgeRowCard(items: badges),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({
    required this.name,
    required this.level,
    required this.workouts,
    required this.weight,
    required this.height,
    required this.age,
  });

  final String name;
  final String level;
  final int workouts;
  final String weight;
  final String height;
  final String? age;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20.0),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30.0,
            backgroundColor: AppColors.surfaceRaised,
            child: Icon(
              Icons.person_outline_rounded,
              color: AppColors.textHigh,
              size: 30.0,
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  '$level • $workouts antrenman',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.textMid),
                ),
                const SizedBox(height: 10.0),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _StatPill(label: 'Kilo', value: weight),
                    _StatPill(label: 'Boy', value: height),
                    if (age != null) _StatPill(label: 'Yaş', value: age!),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(999.0),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Text(
        '$label: $value',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: true,
        iconColor: AppColors.textMid,
        collapsedIconColor: AppColors.textMid,
        textColor: AppColors.textHigh,
        collapsedTextColor: AppColors.textHigh,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16.0),
        childrenPadding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 16.0),
        title: Row(
          children: [
            Expanded(child: Text(title, style: titleStyle)),
            if (trailing != null)
              Text(
                trailing!,
                style: AppText.caption.copyWith(
                  color: AppColors.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.0),
          side: BorderSide(color: AppColors.hairline),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.0),
          side: BorderSide(color: AppColors.hairline),
        ),
        backgroundColor: AppColors.surface,
        collapsedBackgroundColor: AppColors.surface,
        children: [child],
      ),
    );
  }
}

class _MetricItemData {
  const _MetricItemData({required this.label, required this.value});

  final String label;
  final String value;
}

class _MetricGridCard extends StatelessWidget {
  const _MetricGridCard({required this.items});

  final List<_MetricItemData> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12.0) / 2;
        return Wrap(
          spacing: 12.0,
          runSpacing: 12.0,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _MetricTile(data: item),
              ),
          ],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.data});

  final _MetricItemData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.textMid),
          ),
          const SizedBox(height: 6.0),
          Text(data.value, style: AppText.metricS.copyWith(fontSize: 16)),
        ],
      ),
    );
  }
}

class _EditRowData {
  const _EditRowData({
    required this.label,
    required this.value,
    required this.onTap,
    this.key,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final Key? key;
}

/// Düzenlenebilir ölçü satırları: sol etiket, sağda değer ve ok. Değer tam
/// genişliğini alır (ör. "15/04/2005 · 21 yaş" kırpılmaz); gerekirse etiket
/// kısalır.
class _EditList extends StatelessWidget {
  const _EditList({required this.rows});

  final List<_EditRowData> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.hairline),
              InkWell(
                key: row.key,
                onTap: row.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 13.0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          row.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.bodyMuted,
                        ),
                      ),
                      const SizedBox(width: 12.0),
                      Text(
                        row.value,
                        maxLines: 1,
                        softWrap: false,
                        style: AppText.body.copyWith(
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: row.value == '—' ? AppColors.textMuted : null,
                        ),
                      ),
                      const SizedBox(width: 4.0),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BadgeItemData {
  const _BadgeItemData({
    required this.label,
    required this.icon,
    required this.earned,
  });

  final String label;
  final IconData icon;
  final bool earned;
}

class _BadgeRowCard extends StatelessWidget {
  const _BadgeRowCard({required this.items});

  final List<_BadgeItemData> items;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 8.0,
        runSpacing: 8.0,
        children: [
          for (final item in items)
            Opacity(
              opacity: item.earned ? 1.0 : 0.45,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: 9.0,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(999.0),
                  border: Border.all(
                    color: item.earned ? AppColors.emerald : AppColors.hairline,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.earned ? item.icon : Icons.lock_outline_rounded,
                      size: 16.0,
                      color: item.earned
                          ? AppColors.textHigh
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 6.0),
                    Text(
                      item.label,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: item.earned
                            ? AppColors.textHigh
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
