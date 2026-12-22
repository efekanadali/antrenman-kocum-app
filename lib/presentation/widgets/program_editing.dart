// lib/presentation/widgets/program_editing.dart
//
// Kayıtlı bir programın günlerini ve hareketlerini düzenleyen ortak
// bileşenler: gün hareket listesi, katalogdan çoklu hareket seçici,
// set / tekrar / süre düzenleme diyaloğu ve silme onayları.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_day_session_screen.dart';
import 'package:calisthenics_app/presentation/screens/program_day_editor_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/numeric_input_formatters.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Program listesinden [programId]'li programı bulur.
CustomProgram? findProgram(List<CustomProgram>? programs, String programId) {
  if (programs == null) return null;
  for (final program in programs) {
    if (program.id == programId) return program;
  }
  return null;
}

/// [day] gününün antrenman seansını doğrudan açar. Günde hareket yoksa
/// başlatılacak bir şey olmadığından gün düzenleme ekranı açılır.
void startProgramDay(
  BuildContext context,
  CustomProgram program,
  CustomProgramDay day,
) {
  if (day.exercises.isEmpty) {
    openProgramDayEditor(context, program, day);
    return;
  }
  Navigator.pushNamed(
    context,
    AppRoutes.customProgramDaySession,
    arguments: CustomProgramDaySessionArgs(
      programName: program.name,
      day: day,
    ),
  );
}

/// [day] gününün hareket düzenleme ekranını açar.
void openProgramDayEditor(
  BuildContext context,
  CustomProgram program,
  CustomProgramDay day,
) {
  Navigator.pushNamed(
    context,
    AppRoutes.programDayEditor,
    arguments: ProgramDayEditorArgs(
      programId: program.id,
      dayIndex: day.dayIndex,
    ),
  );
}

/// [programId]'li programın güncel halini [edit] ile dönüştürüp kaydeder.
Future<void> editProgram(
  WidgetRef ref,
  String programId,
  CustomProgram Function(CustomProgram program) edit,
) async {
  final notifier = ref.read(customProgramProvider.notifier);
  final current = findProgram(
    ref.read(customProgramProvider).valueOrNull,
    programId,
  );
  if (current == null) return;
  final next = edit(current);
  if (identical(next, current)) return;
  await notifier.updateProgram(next);
}

/// Hareketin set / tekrar satırı (`3 set × 10 tekrar • 40 kg`).
String exerciseTargetLabel(CustomProgramExercise item) {
  return item.isTimed
      ? '${item.sets} set × ${item.value} sn'
      : '${item.sets} set × ${item.value} tekrar'
            '${formatLoadKgSuffix(item.loadKg)}';
}

/// 80 hareketlik hibrit katalog (kalistenik + vücut geliştirme).
List<Exercise> get programExerciseCatalog =>
    FakeExerciseRepository.catalogExercises;

bool _isBodybuilding(String exerciseId) {
  for (final exercise in programExerciseCatalog) {
    if (exercise.id == exerciseId) {
      return exercise.type == ExerciseType.bodybuilding;
    }
  }
  return false;
}

/// Bir antrenman gününü silmeden önce onay ister.
Future<bool> confirmDeleteProgramDay(
  BuildContext context,
  String dayName,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text('Bu Günü Sil', style: AppText.cardTitle),
      content: Text(
        '"$dayName" ve içindeki tüm hareketler programdan kaldırılacak.',
        style: AppText.bodyMuted,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: AppColors.textMid),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const ValueKey('confirm-delete-day'),
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.onAccent,
          ),
          child: const Text('Sil'),
        ),
      ],
    ),
  );
  return result == true;
}

/// Son gün silinmek istendiğinde gösterilen uyarı.
void showMinDaysWarning(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Programda en az 1 antrenman günü kalmalı.')),
  );
}

/// Onay alıp [dayIndex] gününü siler. Silindiyse `true`.
Future<bool> deleteProgramDayFlow(
  BuildContext context,
  WidgetRef ref,
  CustomProgram program,
  CustomProgramDay day,
) async {
  if (!canRemoveProgramDay(program)) {
    showMinDaysWarning(context);
    return false;
  }
  final confirmed = await confirmDeleteProgramDay(context, day.name);
  if (!confirmed) return false;
  await editProgram(
    ref,
    program.id,
    (current) => removeProgramDay(current, day.dayIndex),
  );
  return true;
}

/// Katalogdan (80 hareket) arama ve kas grubu filtresiyle bir veya birden
/// çok hareket seçtirir. Vazgeçilirse `null`.
Future<List<Exercise>?> showExercisePickerSheet(
  BuildContext context, {
  List<Exercise>? catalog,
}) {
  return showModalBottomSheet<List<Exercise>>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) =>
        ExercisePickerSheet(exercises: catalog ?? programExerciseCatalog),
  );
}

/// Bir hareketin hedeflerini (set, tekrar / süre, yük) düzenletir.
Future<CustomProgramExercise?> showExerciseTargetDialog(
  BuildContext context,
  CustomProgramExercise item,
) {
  return showDialog<CustomProgramExercise>(
    context: context,
    builder: (context) => _ExerciseTargetDialog(item: item),
  );
}

/// Bir program gününün hareket listesi: her hareket için düzenleme ve
/// çıkarma, altta "+ Hareket Ekle".
class ProgramDayEditor extends ConsumerWidget {
  const ProgramDayEditor({super.key, required this.program, required this.day});

  final CustomProgram program;
  final CustomProgramDay day;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final picked = await showExercisePickerSheet(context);
    if (picked == null || picked.isEmpty) return;
    await editProgram(
      ref,
      program.id,
      (current) => addExercisesToDay(
        current,
        day.dayIndex,
        picked.map(programExerciseFrom),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    int index,
    CustomProgramExercise item,
  ) async {
    final updated = await showExerciseTargetDialog(context, item);
    if (updated == null) return;
    await editProgram(
      ref,
      program.id,
      (current) => updateExerciseInDay(current, day.dayIndex, index, updated),
    );
  }

  Future<void> _remove(WidgetRef ref, int index) {
    return editProgram(
      ref,
      program.id,
      (current) => removeExerciseFromDay(current, day.dayIndex, index),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (day.exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Text(
              'Bu güne henüz hareket eklenmedi.',
              style: AppText.bodyMuted,
            ),
          )
        else
          for (var i = 0; i < day.exercises.length; i++) ...[
            if (i > 0) const Hairline(),
            _ExerciseEditRow(
              key: ValueKey('day-${day.dayIndex}-exercise-$i'),
              index: i,
              dayIndex: day.dayIndex,
              item: day.exercises[i],
              onEdit: () => _edit(context, ref, i, day.exercises[i]),
              onRemove: () => _remove(ref, i),
            ),
          ],
        const SizedBox(height: AppSpace.md),
        GhostButton(
          key: ValueKey('day-${day.dayIndex}-add-exercise'),
          label: 'Hareket Ekle',
          icon: Icons.add_rounded,
          expand: true,
          onPressed: () => _add(context, ref),
        ),
      ],
    );
  }
}

class _ExerciseEditRow extends StatelessWidget {
  const _ExerciseEditRow({
    super.key,
    required this.index,
    required this.dayIndex,
    required this.item,
    required this.onEdit,
    required this.onRemove,
  });

  final int index;
  final int dayIndex;
  final CustomProgramExercise item;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.exerciseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exerciseTargetLabel(item),
                    style: AppText.caption.copyWith(
                      color: AppColors.textMid,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('edit-exercise-$dayIndex-$index'),
              tooltip: 'Set / tekrar düzenle',
              onPressed: onEdit,
              icon: Icon(
                Icons.edit_outlined,
                size: 20,
                color: AppColors.textMid,
              ),
            ),
            IconButton(
              key: ValueKey('remove-exercise-$dayIndex-$index'),
              tooltip: 'Hareketi çıkar',
              onPressed: onRemove,
              icon: Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Katalogdan çoklu hareket seçici (arama + kas grubu filtresi).
class ExercisePickerSheet extends StatefulWidget {
  const ExercisePickerSheet({super.key, required this.exercises});

  final List<Exercise> exercises;

  @override
  State<ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<ExercisePickerSheet> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = <String>{};
  MuscleRegion? _region;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Hareket, kompartıman ağırlıklarının en az %20'si bu bölgedeyse
  /// o kas grubunu çalıştırıyor sayılır.
  bool _targetsRegion(Exercise exercise, MuscleRegion region) {
    var share = 0.0;
    exercise.compartmentWeights.forEach((c, w) {
      if (c.region == region) share += w;
    });
    return share >= 0.2;
  }

  List<Exercise> get _filtered {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final exercise in widget.exercises)
        if ((query.isEmpty ||
                exercise.name.toLowerCase().contains(query) ||
                exercise.description.toLowerCase().contains(query)) &&
            (_region == null || _targetsRegion(exercise, _region!)))
          exercise,
    ];
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _confirm() {
    final chosen = [
      for (final exercise in widget.exercises)
        if (_selected.contains(exercise.id)) exercise,
    ];
    Navigator.of(context).pop(chosen);
  }

  Widget _chip(String label, MuscleRegion? region) {
    final selected = _region == region;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpace.sm),
      child: ChoiceChip(
        key: ValueKey('picker-region-${region?.name ?? 'all'}'),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.accent,
        backgroundColor: AppColors.surfaceRaised,
        side: BorderSide(color: AppColors.hairline),
        labelStyle: AppText.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.onAccent : AppColors.textMid,
        ),
        onSelected: (_) => setState(() => _region = region),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final count = _selected.length;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              child: TextField(
                key: const ValueKey('exercise-picker-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: AppText.body.copyWith(fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Egzersiz ara',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.textMuted,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              child: Row(
                children: [
                  _chip('Tümü', null),
                  for (final region in MuscleRegion.values)
                    _chip(region.label, region),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpace.page),
                      child: Text(
                        'Aramana uyan hareket bulunamadı.',
                        style: AppText.bodyMuted,
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (context, index) =>
                          const Hairline(indent: AppSpace.page),
                      itemBuilder: (context, index) {
                        final exercise = filtered[index];
                        final checked = _selected.contains(exercise.id);
                        return InkWell(
                          key: ValueKey('picker-item-${exercise.id}'),
                          onTap: () => _toggle(exercise.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.page,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        exercise.name,
                                        style: AppText.body.copyWith(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        exercise.description,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpace.md),
                                Icon(
                                  checked
                                      ? Icons.check_circle
                                      : Icons.add_circle_outline,
                                  size: 20,
                                  color: checked
                                      ? AppColors.accent
                                      : AppColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.md,
                AppSpace.page,
                AppSpace.md,
              ),
              child: PrimaryButton(
                key: const ValueKey('exercise-picker-confirm'),
                label: count == 0 ? 'Hareket seç' : '$count Hareketi Ekle',
                icon: Icons.add_rounded,
                onPressed: count == 0 ? null : _confirm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseTargetDialog extends StatefulWidget {
  const _ExerciseTargetDialog({required this.item});

  final CustomProgramExercise item;

  @override
  State<_ExerciseTargetDialog> createState() => _ExerciseTargetDialogState();
}

class _ExerciseTargetDialogState extends State<_ExerciseTargetDialog> {
  late int _sets = widget.item.sets.clamp(1, 10);
  late int _value = widget.item.value.clamp(_minValue, _maxValue);
  late final bool _askLoad = _isBodybuilding(widget.item.exerciseId);
  late final TextEditingController _load = TextEditingController(
    text: switch (widget.item.loadKg) {
      null => '',
      final kg when kg == kg.roundToDouble() => kg.toStringAsFixed(0),
      final kg => kg.toStringAsFixed(1),
    },
  );

  int get _minValue => widget.item.isTimed ? 5 : 1;
  int get _maxValue => PhysiologicalLimits.repsOrSeconds(
    isTimed: widget.item.isTimed,
  ).max.toInt();

  String? get _loadError =>
      _askLoad ? validateOptionalTargetLoad(_load.text) : null;
  int get _step => widget.item.isTimed ? 5 : 1;

  @override
  void dispose() {
    _load.dispose();
    super.dispose();
  }

  void _save() {
    if (_loadError != null) return;
    final load = _askLoad ? parseLoadKgInput(_load.text) : null;
    Navigator.of(context).pop(
      widget.item.copyWith(
        sets: _sets,
        value: _value,
        loadKg: load,
        clearLoadKg: load == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.item.exerciseName, style: AppText.cardTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperRow(
            key: const ValueKey('target-sets'),
            label: 'Set Sayısı',
            value: _sets,
            onMinus: _sets > 1 ? () => setState(() => _sets--) : null,
            onPlus: _sets < 10 ? () => setState(() => _sets++) : null,
          ),
          _StepperRow(
            key: const ValueKey('target-value'),
            label: widget.item.isTimed ? 'Süre (saniye)' : 'Tekrar Sayısı',
            value: _value,
            onMinus: _value - _step >= _minValue
                ? () => setState(() => _value -= _step)
                : null,
            onPlus: _value + _step <= _maxValue
                ? () => setState(() => _value += _step)
                : null,
          ),
          if (_askLoad)
            TextField(
              key: const ValueKey('target-load'),
              controller: _load,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: decimalInputFormatters(),
              onChanged: (_) => setState(() {}),
              style: AppText.metricS,
              decoration: InputDecoration(
                labelText: 'Hedef yük',
                errorText: _loadError,
                errorMaxLines: 2,
                suffixText: 'kg',
                suffixStyle: AppText.unit,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.textMid),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const ValueKey('target-save'),
          onPressed: _loadError != null ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
          ),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  static VoidCallback? _stepped(VoidCallback? change) => change == null
      ? null
      : () {
          AppHaptics.step();
          change();
        };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.bodyMuted)),
          IconButton(
            tooltip: 'Azalt',
            onPressed: _stepped(onMinus),
            icon: Icon(Icons.remove_rounded, color: AppColors.textHigh),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: AppText.metricM,
            ),
          ),
          IconButton(
            tooltip: 'Artır',
            onPressed: _stepped(onPlus),
            icon: Icon(Icons.add_rounded, color: AppColors.textHigh),
          ),
        ],
      ),
    );
  }
}
