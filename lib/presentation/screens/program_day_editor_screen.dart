// lib/presentation/screens/program_day_editor_screen.dart
//
// Aktif programın tek bir antrenman gününü düzenler: hareket ekleme,
// çıkarma, set / tekrar / süre güncelleme ve günü silme.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_day_session_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/program_editing.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// [ProgramDayEditorScreen] rota argümanı.
class ProgramDayEditorArgs {
  const ProgramDayEditorArgs({required this.programId, required this.dayIndex});

  final String programId;
  final int dayIndex;
}

class ProgramDayEditorScreen extends ConsumerWidget {
  const ProgramDayEditorScreen({super.key, required this.args});

  final ProgramDayEditorArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = findProgram(
      ref.watch(customProgramProvider).valueOrNull,
      args.programId,
    );
    CustomProgramDay? day;
    for (final item in program?.days ?? const <CustomProgramDay>[]) {
      if (item.dayIndex == args.dayIndex) day = item;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(day?.name ?? 'Antrenman günü', style: AppText.cardTitle),
        actions: [
          if (program != null && day != null)
            IconButton(
              key: const ValueKey('day-editor-delete'),
              tooltip: 'Bu Günü Sil',
              icon: Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.textMid,
              ),
              onPressed: () async {
                final deleted = await deleteProgramDayFlow(
                  context,
                  ref,
                  program,
                  day!,
                );
                if (deleted && context.mounted) Navigator.of(context).pop();
              },
            ),
        ],
      ),
      body: program == null || day == null
          ? Center(
              child: Text(
                'Bu gün artık programda yok.',
                style: AppText.bodyMuted,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.section,
              ),
              children: [
                Text(program.name, style: AppText.sectionLabel),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${day.exercises.length} hareket',
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: AppSpace.lg),
                AppSurface(
                  child: ProgramDayEditor(program: program, day: day),
                ),
                const SizedBox(height: AppSpace.xl),
                PrimaryButton(
                  label: 'Antrenmana Başla',
                  icon: Icons.play_arrow_rounded,
                  onPressed: day.exercises.isEmpty
                      ? null
                      : () => Navigator.pushNamed(
                          context,
                          AppRoutes.customProgramDaySession,
                          arguments: CustomProgramDaySessionArgs(
                            programName: program.name,
                            day: day!,
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
