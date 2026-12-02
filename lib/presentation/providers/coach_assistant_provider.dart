// lib/presentation/providers/coach_assistant_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/data/repositories/fake_exercise_repository.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/services/coach_assistant_service.dart';
import 'package:calisthenics_app/presentation/providers/muscle_recovery_provider.dart';

/// 80 hareketlik yerel katalogla çalışan çevrimdışı koç yanıt motoru.
final coachAssistantServiceProvider = Provider<CoachAssistantService>((ref) {
  return CoachAssistantService(
    catalog: FakeExerciseRepository.catalogExercises,
  );
});

/// Sohbetteki tek mesaj: kullanıcı metni ya da asistan yanıtı.
class CoachChatMessage {
  const CoachChatMessage.user(String this.text) : reply = null;

  const CoachChatMessage.coach(CoachReply this.reply) : text = null;

  final String? text;
  final CoachReply? reply;

  bool get fromUser => reply == null;
}

/// Açılış mesajı (hızlı soru çipleri ekranın üstünde ayrıca gösterilir).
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
  List<CoachChatMessage> build() =>
      const [CoachChatMessage.coach(kCoachIntroReply)];

  /// Kullanıcı mesajını ekler ve canlı toparlanma durumuyla yanıtlar.
  void send(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    final recovery = ref.read(muscleRecoveryProvider).valueOrNull ??
        const MuscleRecoveryState();
    final reply = ref.read(coachAssistantServiceProvider).reply(
          trimmed,
          recovery: recovery,
          now: DateTime.now(),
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
