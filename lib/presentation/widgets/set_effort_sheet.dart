// lib/presentation/widgets/set_effort_sheet.dart
//
// Antrenman sırasında set tamamlandığında açılan RIR / ağırlık giriş penceresi.
// Giriş alanları hareketin `bodyWeightRatio` (α_BW) değerine göre değişir ve
// Kaydet butonunun üstünde setin üreteceği MLI canlı olarak gösterilir.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/core/utils/app_haptics.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart' as mli;
import 'package:calisthenics_app/domain/services/mli_calculator.dart';
import 'package:calisthenics_app/domain/validation/physiological_limits.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/numeric_input_formatters.dart';
import 'package:calisthenics_app/presentation/widgets/ui/ui.dart';

/// Set giriş penceresinin yük modeli (hareketin `bodyWeightRatio` değerinden).
enum SetLoadMode {
  /// α_BW = 0: saf dış ağırlık (Lat Pulldown, Bench Press, Curl...).
  external,

  /// α_BW = 1: vücut ağırlığı / kalistenik (Push-up, Pull-up, Plank...).
  bodyweight,

  /// 0 < α_BW < 1: hibrit bileşik hareket (Back Squat, Deadlift...).
  hybrid,
}

/// Hareketin `bodyWeightRatio` değerine göre giriş modu.
SetLoadMode setLoadModeFor(double bodyWeightRatio) {
  if (bodyWeightRatio <= 0.0) return SetLoadMode.external;
  if (bodyWeightRatio >= 1.0) return SetLoadMode.bodyweight;
  return SetLoadMode.hybrid;
}

/// Çift dambıl / kablo hareketlerinde "toplam ağırlık" ipucu gösterilir.
bool isTotalLoadHintExercise(String exerciseName) {
  final name = exerciseName.toLowerCase();
  const keywords = <String>[
    'dumbbell',
    'cable',
    'hammer',
    'lateral raise',
    'rear delt',
    'face pull',
    'pushdown',
    'pallof',
  ];
  return keywords.any(name.contains);
}

const String _lastLoadKeyPrefix = 'last_load_kg_';

/// Kullanıcının bu harekette en son kaydettiği dış ağırlık (kg).
Future<double?> loadLastLiftedWeightKg(String exerciseId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getDouble('$_lastLoadKeyPrefix$exerciseId');
    return (value != null && value > 0) ? value : null;
  } catch (_) {
    return null;
  }
}

/// Hareketin son kullanılan dış ağırlığını saklar.
Future<void> saveLastLiftedWeightKg(String exerciseId, double kg) async {
  if (kg <= 0) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('$_lastLoadKeyPrefix$exerciseId', kg);
  } catch (_) {
    // Kalıcı saklama başarısız olursa yalnızca ön dolgu kaybolur.
  }
}

/// Profil kilosu (kg); kayıt yoksa `null`.
Future<double?> loadProfileBodyWeightKg() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getDouble('profile_weight_kg');
    return (value != null && value > 0) ? value : null;
  } catch (_) {
    return null;
  }
}

/// Set giriş penceresinin sonucu.
class SetEffortResult {
  const SetEffortResult({
    required this.actualValue,
    required this.rir,
    required this.bodyWeightKg,
    this.extraWeightKg = 0.0,
    this.loadKg,
  });

  /// Tamamlanan tekrar ya da saniye.
  final int actualValue;
  final int rir;
  final double bodyWeightKg;

  /// Kalistenik ek yük (yelek, kemer).
  final double extraWeightKg;

  /// Dış ağırlıklı (saf / hibrit) hareketlerde kaldırılan toplam yük.
  final double? loadKg;

  /// Sonucu MLI hesaplamasına girecek sete çevirir.
  mli.WorkoutSet toWorkoutSet({required bool isTimed}) {
    return isTimed
        ? mli.WorkoutSet(
            reps: 0,
            rir: rir,
            durationInSeconds: actualValue,
            extraWeightKg: extraWeightKg,
            bodyWeightKg: bodyWeightKg,
            loadKg: loadKg,
          )
        : mli.WorkoutSet(
            reps: actualValue,
            rir: rir,
            extraWeightKg: extraWeightKg,
            bodyWeightKg: bodyWeightKg,
            loadKg: loadKg,
          );
  }
}

/// Set giriş penceresini açar.
Future<SetEffortResult?> showSetEffortSheet({
  required BuildContext context,
  required mli.Exercise exercise,
  required bool isTimed,
  required int targetValue,
  required double profileBodyWeightKg,
  bool valueEditable = false,
  double? initialBodyWeightKg,
  double? initialLoadKg,
  int defaultRir = 2,
}) {
  return showModalBottomSheet<SetEffortResult>(
    isScrollControlled: true,
    context: context,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
      side: BorderSide(color: AppColors.hairline),
    ),
    builder: (_) => SetEffortSheet(
      exercise: exercise,
      isTimed: isTimed,
      targetValue: targetValue,
      valueEditable: valueEditable,
      profileBodyWeightKg: profileBodyWeightKg,
      initialBodyWeightKg: initialBodyWeightKg,
      initialLoadKg: initialLoadKg,
      defaultRir: defaultRir,
    ),
  );
}

String _formatKg(double kg) {
  if (kg == kg.roundToDouble()) return kg.toStringAsFixed(0);
  return kg.toStringAsFixed(1);
}

/// RIR / ağırlık giriş penceresi.
class SetEffortSheet extends StatefulWidget {
  const SetEffortSheet({
    super.key,
    required this.exercise,
    required this.isTimed,
    required this.targetValue,
    required this.profileBodyWeightKg,
    this.valueEditable = false,
    this.initialBodyWeightKg,
    this.initialLoadKg,
    this.defaultRir = 2,
  });

  final mli.Exercise exercise;
  final bool isTimed;
  final int targetValue;
  final bool valueEditable;

  /// Profil kilosu: dış ağırlıklı hareketlerde normalizasyon için doğrudan
  /// kullanılır.
  final double profileBodyWeightKg;

  /// Kalistenikte vücut ağırlığı alanının ön dolgusu (yoksa profil kilosu).
  final double? initialBodyWeightKg;

  /// Dış ağırlık alanının ön dolgusu (son kullanılan ağırlık); yoksa boş.
  final double? initialLoadKg;
  final int defaultRir;

  @override
  State<SetEffortSheet> createState() => _SetEffortSheetState();
}

class _SetEffortSheetState extends State<SetEffortSheet> {
  late int _rir = widget.defaultRir;
  late final TextEditingController _valueController = TextEditingController(
    text: widget.targetValue.toString(),
  );
  late final TextEditingController _loadController = TextEditingController(
    text: widget.initialLoadKg != null && widget.initialLoadKg! > 0
        ? _formatKg(widget.initialLoadKg!)
        : '',
  );
  late final TextEditingController _extraController = TextEditingController(
    text: '0',
  );
  late final TextEditingController _bodyWeightController =
      TextEditingController(
        text: (widget.initialBodyWeightKg ?? widget.profileBodyWeightKg)
            .toStringAsFixed(1),
      );

  SetLoadMode get _mode => setLoadModeFor(widget.exercise.bodyWeightRatio);

  @override
  void dispose() {
    _valueController.dispose();
    _loadController.dispose();
    _extraController.dispose();
    _bodyWeightController.dispose();
    super.dispose();
  }

  PhysiologicalRange get _valueRange =>
      PhysiologicalLimits.repsOrSeconds(isTimed: widget.isTimed);

  PhysiologicalRange get _loadRange => _mode == SetLoadMode.external
      ? PhysiologicalLimits.externalLoadKg
      : PhysiologicalLimits.hybridLoadKg;

  int? get _value {
    if (!widget.valueEditable) return widget.targetValue;
    final parsed = int.tryParse(_valueController.text.trim());
    if (parsed == null || !_valueRange.contains(parsed.toDouble())) {
      return null;
    }
    return parsed;
  }

  /// Tamamlanan tekrar / süre alanının hata metni; boş alan hata göstermez
  /// (Kaydet yine de pasiftir).
  String? get _valueError {
    if (!widget.valueEditable) return null;
    final text = _valueController.text.trim();
    if (text.isEmpty) return null;
    return _valueRange.validate(int.tryParse(text)?.toDouble());
  }

  double? get _bodyWeight {
    if (_mode != SetLoadMode.bodyweight) return widget.profileBodyWeightKg;
    final parsed = parseDecimalInput(_bodyWeightController.text);
    return _bodyWeightError == null ? parsed : null;
  }

  String? get _bodyWeightError {
    if (_mode != SetLoadMode.bodyweight) return null;
    return PhysiologicalLimits.bodyWeightKg.validate(
      parseDecimalInput(_bodyWeightController.text),
    );
  }

  /// Dış ağırlıklı modlarda kaldırılan yük. Hibritte boş alan 0 sayılır;
  /// saf dış ağırlıkta boş alan henüz girilmemiş demektir (`null`).
  double? get _load {
    if (_mode == SetLoadMode.bodyweight) return null;
    final text = _loadController.text.trim();
    if (text.isEmpty) return _mode == SetLoadMode.hybrid ? 0.0 : null;
    return _loadError == null ? parseDecimalInput(text) : null;
  }

  /// Ağırlık alanının hata metni; boş alan hata göstermez (Kaydet yine de
  /// saf dış ağırlıkta pasiftir).
  String? get _loadError {
    if (_mode == SetLoadMode.bodyweight) return null;
    final text = _loadController.text.trim();
    if (text.isEmpty) return null;
    return _loadRange.validate(parseDecimalInput(text));
  }

  double? get _extra {
    if (_mode != SetLoadMode.bodyweight) return 0.0;
    final text = _extraController.text.trim();
    if (text.isEmpty) return 0.0;
    return _extraError == null ? parseDecimalInput(text) : null;
  }

  String? get _extraError {
    if (_mode != SetLoadMode.bodyweight) return null;
    final text = _extraController.text.trim();
    if (text.isEmpty) return null;
    return PhysiologicalLimits.extraWeightKg.validate(parseDecimalInput(text));
  }

  /// Tüm girişler fizyolojik aralıktaysa sonucu üretir; değilse `null`
  /// (Kaydet pasif kalır).
  SetEffortResult? _buildResult() {
    final value = _value;
    final bodyWeight = _bodyWeight;
    final load = _load;
    final extra = _extra;
    if (value == null || bodyWeight == null || extra == null) return null;
    if (_mode != SetLoadMode.bodyweight && load == null) return null;
    return SetEffortResult(
      actualValue: value,
      rir: _rir,
      bodyWeightKg: bodyWeight,
      extraWeightKg: extra,
      loadKg: _mode == SetLoadMode.bodyweight ? null : load,
    );
  }

  /// Girilmiş ama geçersiz bir değer var mı? (Boş alan hata değildir.)
  bool get _hasInputError =>
      _valueError != null ||
      _loadError != null ||
      _extraError != null ||
      _bodyWeightError != null;

  double? _previewMli(SetEffortResult? result) {
    if (result == null) return null;
    return calculateSetMli(
      exercise: widget.exercise,
      set: result.toWorkoutSet(isTimed: widget.isTimed),
    );
  }

  void _save() {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = _buildResult();
    if (result == null) {
      AppHaptics.warning();
      return;
    }
    Navigator.pop(context, result);
  }

  void _onChanged(String _) => setState(() {});

  InputDecoration _decoration(
    String label, {
    String? hint,
    String? helper,
    String? error,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 2,
      errorText: error,
      errorMaxLines: 3,
    );
  }

  Widget _numberField({
    required Key key,
    required TextEditingController controller,
    required InputDecoration decoration,
    bool decimal = true,
  }) {
    return TextField(
      key: key,
      controller: controller,
      onChanged: _onChanged,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: decimal
          ? decimalInputFormatters()
          : integerInputFormatters(),
      style: AppText.metricS,
      decoration: decoration,
    );
  }

  List<Widget> _loadFields() {
    final bwRatio = widget.exercise.bodyWeightRatio;
    final profileKg = widget.profileBodyWeightKg;
    switch (_mode) {
      case SetLoadMode.external:
        return [
          _numberField(
            key: const ValueKey('set_effort_load_field'),
            controller: _loadController,
            decoration: _decoration(
              'Kaldırılan ağırlık (kg)',
              hint: 'örn. 40',
              helper: isTotalLoadHintExercise(widget.exercise.name)
                  ? 'Toplam kaldırılan ağırlık (kg): çift dambıl / kabloda '
                        'iki tarafın toplamı'
                  : null,
              error: _loadError,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          _InfoNote(
            'Profil kilosu (${profileKg.toStringAsFixed(1)} kg) ile '
            'normalize edilir',
          ),
        ];
      case SetLoadMode.hybrid:
        return [
          _numberField(
            key: const ValueKey('set_effort_load_field'),
            controller: _loadController,
            decoration: _decoration(
              'Kaldırılan ağırlık (kg)',
              hint: 'örn. 60',
              helper: isTotalLoadHintExercise(widget.exercise.name)
                  ? 'Toplam kaldırılan ağırlık (kg): çift dambıl / kabloda '
                        'iki tarafın toplamı'
                  : null,
              error: _loadError,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          _InfoNote(
            'Profil kilosunun %${(bwRatio * 100).round()}\'i '
            '(${(profileKg * bwRatio).toStringAsFixed(1)} kg) biyomekanik '
            'yüke otomatik eklenir.',
          ),
        ];
      case SetLoadMode.bodyweight:
        return [
          _numberField(
            key: const ValueKey('set_effort_body_weight_field'),
            controller: _bodyWeightController,
            decoration: _decoration(
              'Vücut ağırlığı (kg)',
              error: _bodyWeightError,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          _numberField(
            key: const ValueKey('set_effort_extra_weight_field'),
            controller: _extraController,
            decoration: _decoration(
              'Ekstra ağırlık (kg)',
              hint: '0',
              helper: 'Ağırlık yeleği / kemeri',
              error: _extraError,
            ),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTimed = widget.isTimed;
    final result = _buildResult();
    final mliValue = _previewMli(result);

    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xl,
            AppSpace.page,
            AppSpace.xl,
          ) +
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isTimed
                  ? 'Kaç saniye daha durabilirdin?'
                  : 'Kaç tekrar daha çıkarabilirdin?',
              style: AppText.cardTitle,
            ),
            const SizedBox(height: AppSpace.xs),
            Text('Yedekte kalan tekrar (RIR)', style: AppText.caption),
            const SizedBox(height: AppSpace.lg),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: List.generate(isTimed ? 11 : 5, (rir) {
                final isSelected = _rir == rir;
                return GestureDetector(
                  key: ValueKey('set_effort_rir_$rir'),
                  onTap: () {
                    AppHaptics.step();
                    setState(() => _rir = rir);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppColors.accent
                          : AppColors.surfaceRaised,
                    ),
                    child: Text(
                      '$rir',
                      style: AppText.metricS.copyWith(
                        color: isSelected
                            ? AppColors.onAccent
                            : AppColors.textMid,
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpace.xl),
            if (widget.valueEditable) ...[
              _numberField(
                key: const ValueKey('set_effort_value_field'),
                controller: _valueController,
                decimal: false,
                decoration: _decoration(
                  isTimed
                      ? 'Tamamlanan süre (saniye)'
                      : 'Tamamlanan tekrar sayısı',
                  error: _valueError,
                ),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            ..._loadFields(),
            const SizedBox(height: AppSpace.lg),
            const Hairline(),
            const SizedBox(height: AppSpace.md),
            _MliPreview(mli: mliValue, hasError: _hasInputError),
            const SizedBox(height: AppSpace.md),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textMid,
                    ),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  // Pasif "Kaydet"e dokunuş: giriş kabul edilmedi titreşimi.
                  child: GestureDetector(
                    onTap: result == null ? AppHaptics.warning : null,
                    excludeFromSemantics: true,
                    child: PrimaryButton(
                      key: const ValueKey('set_effort_save'),
                      label: 'Kaydet',
                      onPressed: result == null ? null : _save,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outlined,
            size: 16,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: AppText.caption)),
      ],
    );
  }
}

class _MliPreview extends StatelessWidget {
  const _MliPreview({required this.mli, required this.hasError});

  /// Hesaplanan set yükü; eksik ya da geçersiz girişte `null`.
  final double? mli;

  /// Geçersiz bir değer girildi: yalnızca bu durumda uyarı rengi kullanılır.
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    // Henüz değer girilmediyse nötr başlangıç; hata değil.
    final isPending = mli == null && !hasError;
    final valueText = hasError || mli == null
        ? (isPending ? '0.0' : '—')
        : mli!.toStringAsFixed(1);
    final valueColor = hasError
        ? AppColors.danger
        : isPending
        ? AppColors.textMuted
        : AppColors.textHigh;
    return Row(
      key: const ValueKey('set_effort_mli_preview'),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tahmini Set Yükü', style: AppText.bodyMuted),
              if (isPending)
                Text('Değer girildikçe MLI hesaplanır', style: AppText.caption),
            ],
          ),
        ),
        Text(
          valueText,
          key: const ValueKey('set_effort_mli_value'),
          style: AppText.metricM.copyWith(color: valueColor),
        ),
        const SizedBox(width: AppSpace.xs),
        Text('MLI', style: AppText.unit),
      ],
    );
  }
}
