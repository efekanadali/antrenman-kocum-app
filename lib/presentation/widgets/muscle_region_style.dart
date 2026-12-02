// lib/presentation/widgets/muscle_region_style.dart

import 'package:flutter/material.dart';

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';

/// Ana kas bölgelerinin atletik vurgu rengi (kas dağılımı çubukları ve
/// program günü ikon kutucukları).
extension MuscleRegionStyle on MuscleRegion {
  Color get color => switch (this) {
        MuscleRegion.chest => AppColors.brandCoral,
        MuscleRegion.back => AppColors.brandCobalt,
        MuscleRegion.shoulders => AppColors.brandAmber,
        MuscleRegion.arms => AppColors.brandIndigo,
        MuscleRegion.legs => AppColors.brandEmerald,
        MuscleRegion.core => AppColors.brandTeal,
      };
}
