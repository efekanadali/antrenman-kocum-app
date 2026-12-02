// lib/presentation/widgets/recovery_readiness_style.dart

import 'package:flutter/material.dart';

import 'package:calisthenics_app/domain/services/recovery_curve.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';

export 'package:calisthenics_app/domain/services/recovery_curve.dart'
    show RecoveryReadiness, kReadyToTrainPercent, kPartialRecoveryPercent;

/// Hazırbulunuşluk durumunun tema rengi: Antrenmana Hazır → yeşil,
/// Kısmi Toparlanma → sarı, Dinlenme Önerilir → turuncu-kırmızı.
extension RecoveryReadinessStyle on RecoveryReadiness {
  Color get color => switch (this) {
        RecoveryReadiness.ready => AppColors.emerald,
        RecoveryReadiness.partial => AppColors.amber,
        RecoveryReadiness.rest => AppColors.danger,
      };
}
