// lib/core/utils/duration_format.dart

/// Antrenman süresinin gösterimi: değer ve (varsa) birim.
///
/// 1 dakikanın altı `5 sn`, tam dakikalar `12 dk`, diğerleri birimsiz
/// `12:05`; 1 saat ve üstü `1:02:05`.
({String value, String? unit}) durationParts(Duration duration) {
  final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  if (total < 60) return (value: '$total', unit: 'sn');
  final hours = total ~/ 3600;
  final minutes = total % 3600 ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return (
      value: '$hours:${minutes.toString().padLeft(2, '0')}:$seconds',
      unit: null,
    );
  }
  if (total % 60 == 0) return (value: '$minutes', unit: 'dk');
  return (value: '$minutes:$seconds', unit: null);
}

/// [durationParts]'ın tek satırlık hali (`5 sn`, `12 dk`, `12:05`).
String formatDurationLabel(Duration duration) {
  final (:value, :unit) = durationParts(duration);
  return unit == null ? value : '$value $unit';
}
