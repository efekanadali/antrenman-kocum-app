// test/widgets/color_accents_test.dart

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/presentation/screens/home_screen.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/muscle_region_style.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppColors.apply(AppPalette.light));

  test('açık tema tam beyaz zemin, #F8F9FA kart ve 1px kenar kullanır', () {
    const p = AppPalette.light;
    expect(p.background, const Color(0xFFFFFFFF));
    expect(p.surface, const Color(0xFFF8F9FA));
    expect(p.hairline, const Color(0xFFE5E7EB));
    expect(AppSpace.hairline, 1.0);
  });

  test('hero kart iki temada da koyu, CTA enerji gradyanlıdır', () {
    expect(AppPalette.light.heroSurface, const Color(0xFF16181D));
    expect(AppPalette.light.energyStart, const Color(0xFFE11D48));
    expect(AppPalette.light.energyEnd, const Color(0xFFF97316));
    for (final p in [AppPalette.light, AppPalette.dark]) {
      expect(p.heroSurface.computeLuminance(), lessThan(0.05));
      expect(p.showcaseHome.length, 3);
      expect(p.showcaseGym.length, 3);
    }
  });

  test('koyu tema derin obsidyen zemin ve katmanlı yüzey kullanır', () {
    const p = AppPalette.dark;
    expect(p.background, const Color(0xFF090B10));
    expect(p.surface, const Color(0xFF131722));
    expect(p.hairline, const Color(0xFF23293A));
    expect(p.tintAlpha, 0.18);
    expect(AppPalette.light.tintAlpha, 0.12);
  });

  test('her ana kas bölgesinin ayrı bir rengi vardır', () {
    for (final palette in [AppPalette.light, AppPalette.dark]) {
      AppColors.apply(palette);
      final colors = {for (final r in MuscleRegion.values) r.color};
      expect(colors.length, MuscleRegion.values.length);
    }
    AppColors.apply(AppPalette.light);
    expect(MuscleRegion.chest.color, const Color(0xFFF97316));
    expect(MuscleRegion.back.color, const Color(0xFF3B82F6));
    expect(MuscleRegion.legs.color, const Color(0xFF10B981));
  });

  testWidgets('TintedIconBox pastel zemin + canlı ikon çizer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TintedIconBox(
          icon: Icons.insights_outlined,
          color: AppColors.brandCobalt,
        ),
      ),
    );
    final icon = tester.widget<Icon>(find.byIcon(Icons.insights_outlined));
    expect(icon.color, AppColors.brandCobalt);
    final box = tester.widget<Container>(find.byType(Container));
    final deco = box.decoration! as BoxDecoration;
    expect(deco.color, AppColors.brandCobalt.withValues(alpha: 0.12));
  });

  testWidgets('alt navigasyon hap vurgusu öğe yüksekliğini değiştirmez',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Expanded(
                child: AppBottomNavItem(
                  key: ValueKey('on'),
                  icon: Icons.home_outlined,
                  label: 'Ana Sayfa',
                  selected: true,
                ),
              ),
              Expanded(
                child: AppBottomNavItem(
                  key: ValueKey('off'),
                  icon: Icons.person_outline_rounded,
                  label: 'Profil',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final on = tester.getSize(find.byKey(const ValueKey('on')));
    final off = tester.getSize(find.byKey(const ValueKey('off')));
    expect(on.height, off.height);
    // Eski düzen: 6 + 22 (ikon) + 4 + etiket + 6.
    final label = tester.getSize(find.text('Ana Sayfa')).height;
    expect(on.height, closeTo(6 + 22 + 4 + label + 6, 0.01));
  });
}
