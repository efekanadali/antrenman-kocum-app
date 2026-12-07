// lib/presentation/theme/app_typography.dart

import 'package:flutter/painting.dart';

import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Uygulamaya gömülü Google Fonts aileleri (SIL OFL 1.1, `assets/fonts/`).
class AppFonts {
  AppFonts._();

  /// Gövde metinleri, açıklamalar ve butonlar: yüksek okunabilirlik.
  static const String body = 'PlusJakartaSans';

  /// Sayfa/bölüm başlıkları, büyük sayılar ve vurgu etiketleri: sıkıştırılmış
  /// güçlü spor tipografisi.
  static const String display = 'BarlowCondensed';
}

/// Atletik tipografi ölçeği.
///
/// Başlıklar, bölüm etiketleri ve tüm metrikler [AppFonts.display]
/// (Barlow Condensed Bold/ExtraBold); gövde, açıklama ve butonlar
/// [AppFonts.body] (Plus Jakarta Sans). Sayısal metrikler her zaman [tabular]
/// rakamlarla yazılır; böylece değer değiştikçe genişlik oynamaz.
class AppText {
  AppText._();

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// Ekran başlığı: Barlow Condensed 34 / ExtraBold.
  static TextStyle get pageTitle => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
    height: 1.05,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  /// Hero kart başlığı: Barlow Condensed 40 / ExtraBold.
  static TextStyle get heroTitle => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 40,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.3,
    height: 1.0,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  /// Bölüm etiketi: Barlow Condensed 13 / Bold / büyük harf / 1.4 aralık.
  /// Metni çağıran taraf büyük harfe çevirir.
  static TextStyle get sectionLabel => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
    height: 1.2,
    color: AppColors.textMuted,
    fontFeatures: tabular,
  );

  static TextStyle get cardTitle => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    height: 1.25,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  static TextStyle get body => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  static TextStyle get bodyMuted => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: AppColors.textMid,
    fontFeatures: tabular,
  );

  static TextStyle get caption => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    color: AppColors.textMuted,
    fontFeatures: tabular,
  );

  static TextStyle get button => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: tabular,
  );

  // ─── Metrikler (Barlow Condensed, hepsi tabular) ───────────────────────────
  static TextStyle get metricXL => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 52,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.0,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  static TextStyle get metricL => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1.05,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  static TextStyle get metricM => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    height: 1.1,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  static TextStyle get metricS => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    height: 1.15,
    color: AppColors.textHigh,
    fontFeatures: tabular,
  );

  /// Değerin yanındaki birim ("MLI", "sa", "%").
  static TextStyle get unit => TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textMid,
    fontFeatures: tabular,
  );
}

/// Türkçe kurallara uygun büyük harf dönüşümü (i → İ, ı → I).
String trUpper(String text) =>
    text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
