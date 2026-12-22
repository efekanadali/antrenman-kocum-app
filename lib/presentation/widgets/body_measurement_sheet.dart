// lib/presentation/widgets/body_measurement_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/presentation/providers/body_measurements_provider.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/numeric_input_formatters.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Ölçü değerini "78.5 cm" biçiminde, girilmemişse "—" olarak yazar.
String formatMeasurement(double? cm) =>
    cm == null ? '—' : '${cm.toStringAsFixed(cm % 1 == 0 ? 0 : 1)} cm';

/// Bir vücut çevresi ölçüsünü sayısal klavyeyle düzenleyen alt sayfa.
/// Kaydedilen değer [bodyMeasurementsProvider] üzerinden kalıcı yazılır ve
/// izleyen tüm ekranlarda anında güncellenir.
Future<void> showBodyMeasurementSheet(
  BuildContext context,
  WidgetRef ref,
  BodyMeasurement measurement,
) async {
  final current = ref.read(bodyMeasurementsProvider)[measurement];
  final result = await showNumberEditSheet(
    context,
    title: measurement.label,
    hint: 'Mezurayla, kas gevşekken ölç.',
    unit: 'cm',
    initial: current,
    min: 10,
    max: 300,
    allowClear: true,
  );
  if (result == null) return;
  await ref
      .read(bodyMeasurementsProvider.notifier)
      .set(measurement, result.value);
}

/// [showNumberEditSheet] sonucu; `value == null` → kullanıcı değeri sildi.
class NumberEditResult {
  const NumberEditResult(this.value);
  final double? value;
}

/// Sayısal klavyeli tek değer düzenleme alt sayfası (boy, kilo, çevre...).
/// İptalde `null`, kayıtta [NumberEditResult] döner.
Future<NumberEditResult?> showNumberEditSheet(
  BuildContext context, {
  required String title,
  required String unit,
  required double? initial,
  required double min,
  required double max,
  String? hint,
  bool allowClear = false,
}) {
  return showModalBottomSheet<NumberEditResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _MeasurementSheet(
      title: title,
      hint: hint,
      unit: unit,
      initial: initial,
      min: min,
      max: max,
      allowClear: allowClear,
    ),
  );
}

class _MeasurementSheet extends StatefulWidget {
  const _MeasurementSheet({
    required this.title,
    required this.hint,
    required this.unit,
    required this.initial,
    required this.min,
    required this.max,
    required this.allowClear,
  });

  final String title;
  final String? hint;
  final String unit;
  final double? initial;
  final double min;
  final double max;
  final bool allowClear;

  @override
  State<_MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends State<_MeasurementSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == null
        ? ''
        : widget.initial!.toStringAsFixed(widget.initial! % 1 == 0 ? 0 : 1),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  double? get _parsed =>
      double.tryParse(_controller.text.trim().replaceAll(',', '.'));

  bool get _isValid {
    final parsed = _parsed;
    return parsed != null && parsed >= widget.min && parsed <= widget.max;
  }

  String get _rangeError =>
      'Lütfen ${_fmt(widget.min)} – ${_fmt(widget.max)} ${widget.unit} '
      'arasında geçerli bir değer girin';

  void _onChanged(String text) {
    setState(() {
      _error = text.trim().isEmpty || _isValid ? null : _rangeError;
    });
  }

  void _save() {
    final parsed = _parsed;
    if (parsed == null || !_isValid) {
      AppHaptics.warning();
      setState(() => _error = _rangeError);
      return;
    }
    final rounded = (parsed * 10).roundToDouble() / 10;
    Navigator.of(context).pop(NumberEditResult(rounded));
  }

  void _clear() => Navigator.of(context).pop(const NumberEditResult(null));

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.md,
        AppSpace.page,
        AppSpace.xl + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.hairlineStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          Text(
            widget.title,
            style: AppText.body.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          if (widget.hint != null) Text(widget.hint!, style: AppText.caption),
          const SizedBox(height: AppSpace.lg),
          TextField(
            key: const ValueKey('body-measurement-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: decimalInputFormatters(),
            onChanged: _onChanged,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            style: AppText.metricS.copyWith(fontSize: 22),
            decoration: InputDecoration(
              suffixText: widget.unit,
              suffixStyle: AppText.body.copyWith(color: AppColors.textMuted),
              hintText: '0',
              errorText: _error,
              errorMaxLines: 2,
              filled: true,
              fillColor: AppColors.surfaceRaised,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.hairline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.textHigh),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          PrimaryButton(
            key: const ValueKey('body-measurement-save'),
            label: 'Kaydet',
            onPressed: _isValid ? _save : null,
          ),
          if (widget.allowClear && widget.initial != null) ...[
            const SizedBox(height: AppSpace.sm),
            TextButton(
              onPressed: _clear,
              style: TextButton.styleFrom(foregroundColor: AppColors.textMid),
              child: const Text('Ölçüyü sil'),
            ),
          ],
        ],
      ),
    );
  }
}
