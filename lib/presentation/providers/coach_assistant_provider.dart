// lib/presentation/providers/coach_assistant_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/domain/services/coach_user_context_builder.dart';
import 'package:calisthenics_app/presentation/providers/custom_program_provider.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';
import 'package:calisthenics_app/presentation/providers/training_profile_provider.dart';
import 'package:calisthenics_app/presentation/providers/user_name_provider.dart';
import 'package:calisthenics_app/presentation/providers/workout_history_provider.dart';

/// 80 hareketlik yerel katalogla çalışan çevrimdışı koç yanıt motoru.
final coachAssistantServiceProvider = Provider<CoachAssistantService>((ref) {
  return CoachAssistantService(
    catalog: FakeExerciseRepository.catalogExercises,
  );
});

/// Profil'deki boy ve kilo (`SharedPreferences`, girilmemişse `null`).
typedef ProfileBodyStats = ({double? heightCm, double? weightKg});

/// Boy / kilo Profil ekranında doğrudan `SharedPreferences`'a yazıldığı için
/// koç ekranı her açıldığında yeniden okunur.
final profileBodyStatsProvider =
    FutureProvider.autoDispose<ProfileBodyStats>((ref) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return (
      heightCm: prefs.getDouble('profile_height_cm'),
      weightKg: prefs.getDouble('profile_weight_kg'),
    );
  } catch (_) {
    return (heightCm: null, weightKg: null);
  }
});

/// Koç Asistanı'nın kullanıcı bağlamı: ad, rütbe ve test değerleri, ortam,
/// gün sayısı, hedef, aktif program, boy/kilo, seri, antrenman geçmişi ve
/// canlı toparlanma. Hem çevrimdışı yanıtlarda hem system prompt'ta
/// kullanılır.
final coachUserContextProvider = Provider.autoDispose<CoachUserContext>((ref) {
  final body = ref.watch(profileBodyStatsProvider).valueOrNull;
  return buildCoachUserContext(
    displayName: ref.watch(currentUserNameProvider),
    now: DateTime.now(),
    trainingProfile: ref.watch(trainingProfileProvider),
    programs:
        ref.watch(customProgramProvider).valueOrNull ?? const <CustomProgram>[],
    sessions: ref.watch(workoutHistoryProvider).valueOrNull ??
        const <WorkoutSessionSummary>[],
    recovery: ref.watch(muscleRecoveryProvider).valueOrNull ??
        const MuscleRecoveryState(),
    heightCm: body?.heightCm,
    weightKg: body?.weightKg,
  );
});

/// Gelecekte bir dil modeli bağlandığında gönderilecek system prompt.
final coachSystemPromptProvider = Provider.autoDispose<String>((ref) {
  return ref.watch(coachUserContextProvider).toSystemPrompt(DateTime.now());
});

/// Kullanıcının adıyla kişiselleştirilmiş açılış mesajı.
final coachIntroReplyProvider = Provider.autoDispose<CoachReply>((ref) {
  return ref
      .watch(coachAssistantServiceProvider)
      .personalGreeting(
        ref.watch(coachUserContextProvider),
        DateTime.now(),
        withSuggestions: false,
      );
});

/// Sohbetteki tek mesaj: kullanıcı metni ya da asistan yanıtı.
class CoachChatMessage {
  const CoachChatMessage.user(String this.text)
      : reply = null,
        isIntro = false;

  const CoachChatMessage.coach(CoachReply this.reply)
      : text = null,
        isIntro = false;

  /// Açılış mesajı: ekranda [coachIntroReplyProvider] ile güncel adla
  /// çizilir (ad sonradan yüklense ya da değişse de doğru görünür).
  const CoachChatMessage.intro()
      : reply = kCoachIntroReply,
        text = null,
        isIntro = true;

  final String? text;
  final CoachReply? reply;
  final bool isIntro;

  bool get fromUser => reply == null;
}

/// Bağlamsız yedek açılış mesajı (hızlı soru çipleri ekranın üstünde ayrıca
/// gösterilir). Ekranda kişiselleştirilmiş [coachIntroReplyProvider] çizilir.
const CoachReply kCoachIntroReply = CoachReply(
  intent: CoachIntent.greeting,
  text: 'Merhaba, ben koç asistanın. Canlı toparlanma verini ve 80 hareketlik '
      'kataloğu kullanarak bugün ne çalışacağını, sıfırdan nasıl '
      'başlayacağını ve RIR, MLI gibi terimlerin ne anlama geldiğini '
      'anlatabilirim. Yukarıdaki sorulardan birine dokun ya da kendi '
      'sorunu yaz.',
);

/// Koç sohbet geçmişi (uygulama açık kaldığı sürece korunur).
class CoachChatNotifier extends Notifier<List<CoachChatMessage>> {
  @override
  List<CoachChatMessage> build() => const [CoachChatMessage.intro()];

  /// Kullanıcı mesajını ekler; canlı toparlanma durumu ve kullanıcı
  /// bağlamıyla ([coachUserContextProvider]) yanıtlar.
  void send(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    final recovery = ref.read(muscleRecoveryProvider).valueOrNull ??
        const MuscleRecoveryState();
    final reply = ref.read(coachAssistantServiceProvider).reply(
          trimmed,
          recovery: recovery,
          now: DateTime.now(),
          user: ref.read(coachUserContextProvider),
        );
    state = [
      ...state,
      CoachChatMessage.user(trimmed),
      CoachChatMessage.coach(reply),
    ];
  }

  void reset() => state = build();
}

final coachChatProvider =
    NotifierProvider<CoachChatNotifier, List<CoachChatMessage>>(
  CoachChatNotifier.new,
);
