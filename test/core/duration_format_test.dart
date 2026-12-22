// test/core/duration_format_test.dart

import 'package:calisthenics_app/core/utils/duration_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('süre etiketi birimi değere göre seçer', () {
    const cases = {
      -3: '0 sn',
      0: '0 sn',
      5: '5 sn',
      59: '59 sn',
      60: '1 dk',
      65: '1:05',
      720: '12 dk',
      725: '12:05',
      3599: '59:59',
      3600: '1:00:00',
      3725: '1:02:05',
    };
    cases.forEach((seconds, label) {
      expect(
        formatDurationLabel(Duration(seconds: seconds)),
        label,
        reason: '$seconds sn',
      );
    });
  });

  test('saat biçimindeki değerin yanında birim yazılmaz', () {
    expect(durationParts(const Duration(seconds: 725)).unit, isNull);
    expect(durationParts(const Duration(hours: 2)).unit, isNull);
  });
}
