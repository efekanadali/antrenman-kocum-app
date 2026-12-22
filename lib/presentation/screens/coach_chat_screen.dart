// lib/presentation/screens/coach_chat_screen.dart
//
// Bağlam duyarlı biyomekanik koç asistanı sohbet ekranı. Yanıtlar çevrimdışı
// `CoachAssistantService` tarafından canlı toparlanma verisiyle üretilir.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/presentation/providers/coach_assistant_provider.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/routes/app_routes.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_day_session_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/recovery_readiness_style.dart';
import 'package:calisthenics_app/presentation/widgets/scientific_model_sheet.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

class CoachChatScreen extends ConsumerStatefulWidget {
  const CoachChatScreen({super.key});

  @override
  ConsumerState<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends ConsumerState<CoachChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _applying = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send(String text) {
    if (text.trim().isEmpty) return;
    ref.read(coachChatProvider.notifier).send(text);
    _controller.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// Başlangıç programını aktif program olarak kaydeder (Ana Sayfa'da
  /// bugünün antrenmanı olur) ve ilk günü başlatır.
  Future<void> _applyBeginnerProgram() async {
    if (_applying) return;
    setState(() => _applying = true);
    final program = ref
        .read(coachAssistantServiceProvider)
        .buildBeginnerProgram(DateTime.now());
    final notifier = ref.read(customProgramProvider.notifier);
    final existing = ref.read(customProgramProvider).valueOrNull ?? const [];
    try {
      if (existing.any((p) => p.id == program.id)) {
        await notifier.removeProgram(program.id);
      }
      await notifier.addProgram(program);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Başlangıç Programı aktif programın olarak kaydedildi.'),
      ),
    );
    Navigator.of(context).pushNamed(
      AppRoutes.customProgramDaySession,
      arguments: CustomProgramDaySessionArgs(
        programName: program.name,
        day: program.days.first,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(coachChatProvider);
    // Canlı toparlanma akışını açık tutar; yanıtlar gönderim anındaki en
    // güncel değeri okur.
    ref.watch(muscleRecoveryProvider);
    // Kullanıcı bağlamını (ad, rütbe, program …) açık tutar; açılış mesajı
    // güncel adla çizilir.
    final intro = ref.watch(coachIntroReplyProvider);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                canPop ? AppSpace.sm : AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.md,
              ),
              child: Row(
                children: [
                  if (canPop)
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      tooltip: 'Geri',
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textHigh,
                        size: 22,
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Koç Asistanı',
                          style: AppText.pageTitle.copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Çevrimdışı · canlı toparlanma verinle',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(coachChatProvider.notifier).reset(),
                    tooltip: 'Sohbeti temizle',
                    icon: Icon(
                      Icons.refresh_outlined,
                      color: AppColors.textMid,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            const ReferenceNote(
              kCoachReferenceNote,
              key: ValueKey('coach-reference-note'),
              padding: EdgeInsets.fromLTRB(
                AppSpace.page,
                0,
                AppSpace.page,
                AppSpace.md,
              ),
            ),
            _QuickQuestions(onTap: _send),
            const SizedBox(height: AppSpace.sm),
            const Hairline(),
            Expanded(
              child: ListView.builder(
                key: const ValueKey('coach-messages'),
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.lg,
                  AppSpace.page,
                  AppSpace.lg,
                ),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    child: message.fromUser
                        ? _UserBubble(text: message.text ?? '')
                        : _CoachBubble(
                            reply: message.isIntro ? intro : message.reply!,
                            applying: _applying,
                            onSuggestion: _send,
                            onApplyBeginner: _applyBeginnerProgram,
                          ),
                  );
                },
              ),
            ),
            _InputBar(controller: _controller, onSend: _send),
          ],
        ),
      ),
    );
  }
}

/// Ekranın üstündeki, tek dokunuşla gönderilen hızlı soru çipleri.
class _QuickQuestions extends StatelessWidget {
  const _QuickQuestions({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('coach-quick-questions'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Row(
        children: [
          for (var i = 0; i < kCoachQuickQuestions.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.sm),
            _QuestionChip(
              label: kCoachQuickQuestions[i],
              onTap: () => onTap(kCoachQuickQuestions[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionChip extends StatelessWidget {
  const _QuestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: AppColors.hairlineStrong,
          width: AppSpace.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.sm,
          ),
          child: Text(
            label,
            style: AppText.caption.copyWith(
              color: AppColors.textHigh,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.md,
            ),
            child: Text(text, style: AppText.body),
          ),
        ),
      ),
    );
  }
}

class _CoachBubble extends StatelessWidget {
  const _CoachBubble({
    required this.reply,
    required this.applying,
    required this.onSuggestion,
    required this.onApplyBeginner,
  });

  final CoachReply reply;
  final bool applying;
  final ValueChanged<String> onSuggestion;
  final VoidCallback onApplyBeginner;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.9,
        ),
        child: AppSurface(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                'Koç',
                padding: EdgeInsets.only(bottom: AppSpace.sm),
              ),
              Text(
                reply.decision,
                key: const ValueKey('coach-decision'),
                style: AppText.cardTitle,
              ),
              for (final point in reply.points)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•', style: AppText.bodyMuted),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(child: Text(point, style: AppText.body)),
                    ],
                  ),
                ),
              if (reply.regions.isNotEmpty) ...[
                const SizedBox(height: AppSpace.lg),
                const SectionHeader(
                  'Canlı toparlanma',
                  padding: EdgeInsets.only(bottom: AppSpace.sm),
                ),
                for (final r in reply.regions) _ReadinessRow(readiness: r),
              ],
              if (reply.exercises.isNotEmpty) ...[
                const SizedBox(height: AppSpace.md),
                for (var i = 0; i < reply.exercises.length; i++) ...[
                  if (i > 0) const Hairline(),
                  _ExerciseRow(suggestion: reply.exercises[i]),
                ],
              ],
              if (reply.action == CoachActionType.applyBeginnerProgram) ...[
                const SizedBox(height: AppSpace.lg),
                PrimaryButton(
                  key: const ValueKey('coach-apply-beginner'),
                  label: 'Bu Başlangıç Programını Uygula',
                  icon: Icons.play_arrow_outlined,
                  onPressed: applying ? null : onApplyBeginner,
                ),
              ],
              if (reply.suggestions.isNotEmpty) ...[
                const SizedBox(height: AppSpace.lg),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    for (final s in reply.suggestions)
                      _QuestionChip(label: s, onTap: () => onSuggestion(s)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({required this.readiness});

  final CoachRegionReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final color = RecoveryReadiness.fromPercent(readiness.percent).color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(readiness.region.label, style: AppText.bodyMuted),
          ),
          Expanded(
            child: SegmentedBar(
              value: readiness.percent / 100,
              color: color,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          SizedBox(
            width: 44,
            child: Text(
              '%${readiness.percent}',
              textAlign: TextAlign.right,
              style: AppText.metricS.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.suggestion});

  final CoachExerciseSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final exercise = suggestion.exercise;
    return InkWell(
      key: ValueKey('coach-exercise-${exercise.id}'),
      onTap: () =>
          Navigator.of(context).pushNamed(AppRoutes.detail, arguments: exercise),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: AppText.cardTitle.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(suggestion.reason, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Icon(
              Icons.chevron_right_outlined,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.onSend});

  final TextEditingController controller;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.hairline, width: AppSpace.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.md,
          AppSpace.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('coach-input'),
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: onSend,
                minLines: 1,
                maxLines: 4,
                style: AppText.body,
                cursorColor: AppColors.textHigh,
                decoration: InputDecoration(
                  hintText: 'Koçuna bir soru sor…',
                  hintStyle: AppText.bodyMuted,
                  filled: true,
                  fillColor: AppColors.surfaceRaised,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.md,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Material(
              color: AppColors.accent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('coach-send'),
                onTap: () => onSend(controller.text),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.arrow_upward_outlined,
                    size: 20,
                    color: AppColors.onAccent,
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
