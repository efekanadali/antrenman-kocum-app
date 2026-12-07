// lib/presentation/widgets/numeric_input_formatters.dart
//
// Sayısal alanlar için klavye seviyesinde giriş sınırları: milyonluk değerler
// ya da "1.2.3" gibi bozuk girişler alana hiç yazılamaz.

import 'package:flutter/services.dart';

/// Yalnızca rakam ve en fazla bir ondalık ayırıcıya (nokta ya da virgül) izin
/// verir; kurala uymayan düzenleme reddedilir ve önceki değer korunur.
class SingleDecimalSeparatorFormatter extends TextInputFormatter {
  const SingleDecimalSeparatorFormatter();

  static final RegExp _pattern = RegExp(r'^\d*[.,]?\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _pattern.hasMatch(newValue.text) ? newValue : oldValue;
  }
}

/// Ondalık ağırlık / ölçü alanı: tek ayırıcı, en fazla [maxLength] karakter
/// (varsayılan 6, ör. `500.0`).
List<TextInputFormatter> decimalInputFormatters({int maxLength = 6}) => [
  const SingleDecimalSeparatorFormatter(),
  LengthLimitingTextInputFormatter(maxLength),
];

/// Tam sayı alanı (tekrar, saniye): yalnızca rakam, en fazla [maxLength]
/// karakter.
List<TextInputFormatter> integerInputFormatters({int maxLength = 3}) => [
  FilteringTextInputFormatter.digitsOnly,
  LengthLimitingTextInputFormatter(maxLength),
];
