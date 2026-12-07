// lib/presentation/screens/program_manage_screen.dart
//
// "Program detayı": aktif programın adını, haftalık gün sayısını ve tüm
// günlerin hareketlerini tek ekranda düzenleme / silme görünümü.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/services/program_editor.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/program_editing.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

class ProgramManageScreen extends ConsumerStatefulWidget {
  const ProgramManageScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<ProgramManageScreen> createState() =>
      _ProgramManageScreenState();
}

class _ProgramManageScreenState extends ConsumerState<ProgramManageScreen> {
  late final TextEditingController _name = TextEditingController(
    text:
        findProgram(
          ref.read(customProgramProvider).valueOrNull,
          widget.programId,
        )?.name ??
        '',
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    await editProgram(
      ref,
      widget.programId,
      (current) => renameProgram(current, _name.text),
    );
  }

  Future<void> _deleteProgram(CustomProgram program) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Programı Sil', style: AppText.cardTitle),
        content: Text(
          '"${program.name}" programını silmek istediğine emin misin?',
          style: AppText.bodyMuted,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: AppColors.textMid),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-program'),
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
    if (confirmed != true) return;
    await ref.read(customProgramProvider.notifier).removeProgram(program.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final program = findProgram(
      ref.watch(customProgramProvider).valueOrNull,
      widget.programId,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Program detayı', style: AppText.cardTitle),
      ),
      body: program == null
          ? Center(child: Text('Program bulunamadı.', style: AppText.bodyMuted))
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.section,
              ),
              children: [
                const SectionHeader('Program adı'),
                const SizedBox(height: AppSpace.sm),
                TextField(
                  key: const ValueKey('program-name-field'),
                  controller: _name,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _saveName(),
                  onTapOutside: (_) => _saveName(),
                  style: AppText.body.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'Haftalık gün',
                        value: '${program.days.length}',
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: _Metric(
                        label: 'Toplam hareket',
                        value: '${program.totalExercises}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.section),
                const SectionHeader('Antrenman günleri'),
                const SizedBox(height: AppSpace.sm),
                for (final day in program.days) ...[
                  AppSurface(
                    key: ValueKey('manage-day-${day.dayIndex}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(day.name, style: AppText.cardTitle),
                            ),
                            IconButton(
                              key: ValueKey(
                                'manage-delete-day-${day.dayIndex}',
                              ),
                              tooltip: 'Bu Günü Sil',
                              onPressed: () => deleteProgramDayFlow(
                                context,
                                ref,
                                program,
                                day,
                              ),
                              icon: Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: canRemoveProgramDay(program)
                                    ? AppColors.textMid
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const Hairline(),
                        ProgramDayEditor(program: program, day: day),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
                GhostButton(
                  key: const ValueKey('manage-add-day'),
                  label: 'Antrenman Günü Ekle',
                  icon: Icons.add_rounded,
                  expand: true,
                  onPressed: () => editProgram(ref, program.id, addProgramDay),
                ),
                const SizedBox(height: AppSpace.section),
                GhostButton(
                  key: const ValueKey('manage-delete-program'),
                  label: 'Programı Sil',
                  icon: Icons.delete_outline,
                  expand: true,
                  foregroundColor: AppColors.danger,
                  iconColor: AppColors.danger,
                  onPressed: () => _deleteProgram(program),
                ),
              ],
            ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption),
          const SizedBox(height: AppSpace.xs),
          Text(value, style: AppText.metricM),
        ],
      ),
    );
  }
}
