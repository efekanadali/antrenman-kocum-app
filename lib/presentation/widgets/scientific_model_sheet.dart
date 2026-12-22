// lib/presentation/widgets/scientific_model_sheet.dart
//
// Bilimsel model ve metodoloji bilgilendirmesi: hesaplanan yük ve toparlanma
// değerlerinin popülasyon ortalamalarına dayalı referans değerler olduğunu
// açıklayan metinler ve Profil'den açılan alt pencere.

import 'package:flutter/material.dart';

import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Ana Sayfa hazırlık göstergesindeki (i) ile açılan referans notu.
const String kRecoveryReferenceNote =
    'Hesaplamalar sağlıklı yetişkin popülasyon ortalamalarına dayalı referans '
    'değerlerdir; uyku, beslenme ve antrenman geçmişine göre bireysel '
    'farklılık gösterebilir.';

/// Koç Asistanı karşılama alanındaki alt bilgi satırı.
const String kCoachReferenceNote =
    'Öneriler canlı toparlanma verileriniz ve genel fizyolojik referans '
    'değerler baz alınarak sunulur.';

/// Hazırlık yüzdesinin yanındaki (i): [kRecoveryReferenceNote] metnini kısa
/// bir alt pencerede gösterir.
Future<void> showRecoveryReferenceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('recovery-reference-sheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const SizedBox(height: AppSpace.xl),
            Text(
              'Hazırlık yüzdesi hakkında',
              style: AppText.pageTitle.copyWith(fontSize: 22),
            ),
            const SizedBox(height: AppSpace.md),
            Text(kRecoveryReferenceNote, style: AppText.bodyMuted),
          ],
        ),
      ),
    ),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.hairlineStrong,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// "Bilimsel Model ve Referanslar" alt penceresini açar.
Future<void> showScientificModelSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const ScientificModelSheet(),
  );
}

class ScientificModelSheet extends StatelessWidget {
  const ScientificModelSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        key: const ValueKey('scientific-model-sheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const SizedBox(height: AppSpace.xl),
            Text(
              trUpper('Metodoloji'),
              style: AppText.sectionLabel,
            ),
            const SizedBox(height: 6),
            Text(
              'Bilimsel Model ve Referanslar',
              style: AppText.pageTitle.copyWith(fontSize: 22),
            ),
            const SizedBox(height: AppSpace.xl),
            const _ModelPoint(
              icon: Icons.functions_outlined,
              title: 'Kalibre edilmiş mühendislik sabitleri',
              body:
                  'Muscular Load Index (MLI), 18 alt kompartımanın MEV/MRV '
                  'eşikleri ve doza bağlı toparlanma eğrisi; sEMG, RIR ve '
                  'egzersiz fizyolojisi literatüründeki popülasyon '
                  'ortalamalarına göre kalibre edilmiş mühendislik '
                  'sabitleridir.',
            ),
            const Hairline(),
            const _ModelPoint(
              icon: Icons.person_outline_rounded,
              title: 'Bireysel değişkenlik',
              body:
                  'Bireysel iyileşme hızı; yaş, antrenman deneyimi, uyku '
                  'kalitesi ve kalori/protein alımına göre değişkenlik '
                  'gösterebilir.',
            ),
            const Hairline(),
            const _ModelPoint(
              icon: Icons.health_and_safety_outlined,
              title: 'Rehberlik amaçlıdır',
              body:
                  'Bu veriler antrenman planlamasına rehberlik amaçlıdır, '
                  'tıbbi tavsiye yerine geçmez.',
            ),
          ],
        ),
      ),
    );
  }
}

class _ModelPoint extends StatelessWidget {
  const _ModelPoint({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: AppColors.textMid),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(body, style: AppText.bodyMuted.copyWith(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
