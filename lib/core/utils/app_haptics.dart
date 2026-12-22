// lib/core/utils/app_haptics.dart
//
// Uygulamanın dokunsal dili: olay önem kazandıkça titreşim güçlenir. Ekranlar
// doğrudan HapticFeedback yerine buradaki adları kullanır.

import 'dart:async';

import 'package:flutter/services.dart';

class AppHaptics {
  AppHaptics._();

  /// Tekrar / süre / slider adımı, dinlenmeyi atlama gibi küçük seçimler.
  static void step() => unawaited(HapticFeedback.selectionClick());

  /// Bir set tamamlandı.
  static void setCompleted() => unawaited(HapticFeedback.lightImpact());

  /// Dinlenme süresi kendiliğinden bitti.
  static void restFinished() => unawaited(HapticFeedback.mediumImpact());

  /// Antrenman tamamlandı.
  static void workoutCompleted() => unawaited(HapticFeedback.mediumImpact());

  /// Çıkış uyarısı ya da kabul edilmeyen giriş.
  static void warning() => unawaited(HapticFeedback.heavyImpact());
}
