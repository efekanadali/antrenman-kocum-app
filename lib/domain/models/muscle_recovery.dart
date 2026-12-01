// lib/domain/models/muscle_recovery.dart

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/services/muscle_key_mapper.dart';

/// Toparlanma takibinde kullanılan 6 ana kas grubu.
///
/// Geriye dönük uyumluluk için [MuscleRegion]'ın takma adıdır; `name`
/// değerleri (Firestore doküman id'leri) ve `label` etiketleri aynıdır.
typedef RecoveryMuscle = MuscleRegion;

/// Farklı kaynaklardan gelen kas anahtarlarını (enum adı, Türkçe etiket)
/// ana gruplardan birine eşler. Eşleşmeyen anahtarlar (ör. "Genel") için
/// `null` döner. [regionFromKey]'e yönlendirir.
RecoveryMuscle? recoveryMuscleFromKey(String rawKey) => regionFromKey(rawKey);

/// Bir kas grubunun son antrenmanı ve toparlanma durumu.
class MuscleRecoveryRecord {
  const MuscleRecoveryRecord({
    required this.muscle,
    required this.lastTrainedAt,
    required this.recoveryHours,
    required this.averageRir,
    required this.load,
    this.fatigue = 1.0,
  });

  final RecoveryMuscle muscle;
  final DateTime lastTrainedAt;
  final double recoveryHours;
  final double averageRir;
  final double load;

  /// Seans sonu akut yorgunluk `F(0)` (0–1). Eski kayıtlarda 1.0 (doğrusal
  /// toparlanma).
  final double fatigue;

  DateTime get readyAt =>
      lastTrainedAt.add(Duration(minutes: (recoveryHours * 60).round()));

  /// [now] anında kalan yorgunluk `F(0) × max(0, 1 − t / τ_req)`.
  double residualFatigueAt(DateTime now) {
    if (fatigue <= 0 || recoveryHours <= 0) return 0.0;
    final elapsedHours = now.difference(lastTrainedAt).inMinutes / 60.0;
    final remaining = 1 - (elapsedHours < 0 ? 0.0 : elapsedHours) / recoveryHours;
    return fatigue * (remaining > 0 ? remaining : 0.0);
  }

  /// 0.0 – 1.0 arası toparlanma oranı `1 − F(0) × max(0, 1 − t / τ_req)`.
  double progressAt(DateTime now) => 1 - residualFatigueAt(now);

  bool isReadyAt(DateTime now) => !now.isBefore(readyAt);

  Duration remainingAt(DateTime now) {
    final remaining = readyAt.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Map<String, dynamic> toMap() => {
        'muscle': muscle.name,
        'lastTrainedAt': lastTrainedAt.toIso8601String(),
        'recoveryHours': recoveryHours,
        'averageRir': averageRir,
        'load': load,
        'fatigue': fatigue,
      };

  static MuscleRecoveryRecord? fromMap(Map<String, dynamic> map) {
    final muscleName = map['muscle'] as String?;
    final muscle = RecoveryMuscle.values
        .where((m) => m.name == muscleName)
        .firstOrNull;
    final trainedAt = DateTime.tryParse('${map['lastTrainedAt']}');
    if (muscle == null || trainedAt == null) return null;
    return MuscleRecoveryRecord(
      muscle: muscle,
      lastTrainedAt: trainedAt,
      recoveryHours: (map['recoveryHours'] as num?)?.toDouble() ?? 24.0,
      averageRir: (map['averageRir'] as num?)?.toDouble() ?? 2.0,
      load: (map['load'] as num?)?.toDouble() ?? 0.0,
      fatigue: (map['fatigue'] as num?)?.toDouble() ?? 1.0,
    );
  }
}
