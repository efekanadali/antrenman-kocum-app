// lib/presentation/widgets/ui/exercise_form_preview.dart
//
// 2 fazlı form önizleme: hareketin Başlangıç (Faz 1) ve Tepe / Kasılma
// (Faz 2) pozisyonları arasında ileri-geri oynayan hacimli sporcu silüeti.
//
// * `assets/exercises/<exercise.id>_1.png` ve `_2.png` varsa iki fotoğraf
//   arasında geçiş yapılır; yoksa (veya yüklenemezse) silüet çizilir.
// * Her hareket 10 biyomekanik kalıptan birine eşlenir (katalogdaki 80
//   hareket id bazında, bilinmeyenler isim / kas dağılımıyla). Her varyant
//   iki poz tanımlar (kalça konumu, gövde açısı, el / ayak bileği
//   hedefleri); dirsek ve diz iki kemikli IK ile çözülür, böylece yere / bara
//   temas eden uzuvlar interpolasyon boyunca yerinde kalır.
// * Silüet `AnatomicalMuscleMap` görsel dilini izler: dolgulu kas blokları,
//   kart renginde kas araları, hedef kaslar `AppColors.activation` ile
//   (yüksek yük tam ton + ışıltı, ikincil yük soluk ton).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/enums/muscle_group.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/services/form_kinematics.dart';
import 'package:calisthenics_app/presentation/theme/app_theme.dart';
import 'package:calisthenics_app/presentation/widgets/ui/app_segmented_control.dart';
import 'package:calisthenics_app/presentation/widgets/ui/app_surface.dart';
import 'package:calisthenics_app/presentation/widgets/ui/hairline.dart';

/// Hareketin iki fazını (Başlangıç ↔ Tepe) gösteren önizleme kartı.
class ExerciseFormPreview extends StatefulWidget {
  const ExerciseFormPreview({
    super.key,
    required this.exercise,
    this.duration = const Duration(milliseconds: 1300),
    this.headerTrailing,
    @visibleForTesting this.debugMirrored = false,
  });

  final Exercise exercise;

  /// Başlık satırının sağına eklenen isteğe bağlı öğe (ör. aktif antrenman
  /// ekranındaki `Form` / `Kaslar` geçişi).
  final Widget? headerTrailing;

  /// Sağ / sol alternatif hareketlerde (Archer, Lunge) ikinci tarafla başlar
  /// (testler ve ekran görüntüleri için).
  final bool debugMirrored;

  /// Tek yön (Başlangıç → Tepe) süresi.
  final Duration duration;

  /// Kartın sağ üstündeki hareket tipi etiketi, ör. "Dikey Çekiş · Barfiks".
  static String patternLabelFor(Exercise exercise) {
    final spec = _specFor(_classify(exercise));
    final name = _idLabels[exercise.id] ?? spec.label;
    return '${spec.category.label} · $name';
  }

  /// Kartın altında gösterilen tek cümlelik "Biyomekanik Form Farkı".
  static String formCueFor(Exercise exercise) => biomechanicalFormCue(exercise);

  /// Varyasyon geometrisi (testler için): çizimde gerçekten uygulanan
  /// kinematik değerler. Açılar derece; uzunluklar figür birimi.
  ///
  /// * `bodyAngleTop` / `bodyAngleBottom`: yan görünümde ayak bileği → omuz
  ///   çizgisinin yatayla açısı (+ baş yukarı), Başlangıç / Bitiş.
  /// * `torsoAxis`: Bitiş fazında gövdenin (kalça → omuz) yatayla açısı.
  /// * `leanOffset`: Başlangıçta omzun el bileğinin önüne kayması.
  /// * `platform`: yükseltinin olduğu uç.
  /// * `frontHandHalfWidth` / `frontElbowHalfWidth`: ön görünümde el ve
  ///   (Bitiş fazında) dirsek yarı aralığı; `frontStanceHalfWidth` ayak.
  /// * `frontElbowInner`: ön görünümde Bitiş fazında (çalışan, destek)
  ///   dirsek iç açıları; `frontKneeInner` aynı sırayla diz.
  /// * `hipFlexion`: Bitiş fazında gövde ile bacak arası kalça fleksiyonu.
  @visibleForTesting
  static ({
    FormKinematics kinematics,
    double bodyAngleTop,
    double bodyAngleBottom,
    double torsoAxis,
    double leanOffset,
    FormPlatform platform,
    double frontHandHalfWidth,
    double frontElbowHalfWidth,
    double frontStanceHalfWidth,
    (double, double) frontElbowInner,
    (double, double) frontKneeInner,
    double hipFlexion,
  })
  geometry(Exercise exercise) => _geometry(exercise);

  /// Belirli bir karede figürün kilit noktaları (testler için). [mirrored]:
  /// alternatif tekrarın ikinci yarısı (sol taraf çalışır).
  @visibleForTesting
  static FormProbe probe(
    Exercise exercise, {
    double t = 1.0,
    bool mirrored = false,
  }) => _probe(exercise, t, mirrored);

  /// Eşleme denetimi (testler için): hareketin kalıbı, varyantı, varsayılan
  /// kamera açısı, izometrik sabit tutuş olup olmadığı ve katalog tablosundan
  /// (id ile) mi yoksa yedek eşlemeden mi geldiği.
  @visibleForTesting
  static ({
    String category,
    String movement,
    bool frontByDefault,
    bool isometricHold,
    bool mappedById,
  })
  describe(Exercise exercise) {
    final v = _classify(exercise);
    final spec = _specFor(v);
    return (
      category: spec.category.label,
      movement: v.name,
      frontByDefault: _defaultFront(exercise, v),
      isometricHold: spec.isometric,
      mappedById: _idVariants.containsKey(exercise.id),
    );
  }

  /// Anatomi denetimi (testler için): t = 0, 0.5 ve 1 karelerinde yan ve
  /// ön görünümde kemik boyu, eklem açı sınırı ve bükülme yönü ihlalleri.
  @visibleForTesting
  static List<String> anatomyViolations(Exercise exercise) =>
      _anatomyViolations(exercise);

  @override
  State<ExerciseFormPreview> createState() => _ExerciseFormPreviewState();
}

/// Oynatma kontrollerinin üstündeki tek cümlelik biyomekanik form farkı.
class _FormCue extends StatelessWidget {
  const _FormCue({required this.cue});

  final String cue;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Biyomekanik form farkı: $cue',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'FORM FARKI  ',
              style: AppText.sectionLabel.copyWith(
                fontSize: 11.5,
                color: AppColors.textMid,
              ),
            ),
            TextSpan(text: cue),
          ],
        ),
        key: const ValueKey('form-cue'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(
          fontSize: 12.5,
          height: 1.35,
          color: AppColors.textMid,
        ),
      ),
    );
  }
}

/// İzometrik hareketlerde oynatma / faz seçici yerine gösterilen rozet.
class _IsometricBadge extends StatelessWidget {
  const _IsometricBadge();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 16, color: AppColors.textMid),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'İzometrik Tutuş · Sabit Form',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMid,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseFormPreviewState extends State<ExerciseFormPreview>
    with SingleTickerProviderStateMixin {
  static Future<Set<String>>? _assetsFuture;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final CurvedAnimation _eased = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutSine,
  );

  bool _playing = true;
  bool _autoplayResolved = false;
  int _pinnedPhase = 0;
  ({String start, String end})? _photos;

  late _Variant _variant = _classify(widget.exercise);
  late Map<_Part, double> _intensity = _partIntensities(widget.exercise);
  late String _label = ExerciseFormPreview.patternLabelFor(widget.exercise);
  late _Spec _spec = _resolveSpec(widget.exercise);
  late _Grip _grip = _resolveGrip(widget.exercise, _variant);
  late String _cue = biomechanicalFormCue(widget.exercise);
  late bool _frontView = _defaultFront(widget.exercise, _variant);

  /// Sağ / sol alternatif tekrar: her tam döngüde (Başlangıç → Bitiş →
  /// Başlangıç) çalışan taraf değişir.
  late bool _alternates = _alternatesFor(widget.exercise, _variant);
  late bool _mirror = widget.debugMirrored;
  late bool _walking = _walkingFor(widget.exercise, _variant);
  AnimationStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_onStatus);
    _resolvePhotos();
  }

  void _onStatus(AnimationStatus status) {
    final turned =
        status == AnimationStatus.forward &&
        _lastStatus == AnimationStatus.reverse;
    _lastStatus = status;
    if (turned && _alternates && _playing && mounted) {
      setState(() => _mirror = !_mirror);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_autoplayResolved) return;
    _autoplayResolved = true;
    // "Hareketi azalt" erişilebilirlik ayarında otomatik oynatma yapılmaz.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _playing = false;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant ExerciseFormPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.exercise.id != widget.exercise.id ||
        oldWidget.exercise.name != widget.exercise.name) {
      _variant = _classify(widget.exercise);
      _intensity = _partIntensities(widget.exercise);
      _label = ExerciseFormPreview.patternLabelFor(widget.exercise);
      _spec = _resolveSpec(widget.exercise);
      _grip = _resolveGrip(widget.exercise, _variant);
      _cue = biomechanicalFormCue(widget.exercise);
      _alternates = _alternatesFor(widget.exercise, _variant);
      _walking = _walkingFor(widget.exercise, _variant);
      _mirror = widget.debugMirrored;
      _frontView = _defaultFront(widget.exercise, _variant);
      _photos = null;
      _resolvePhotos();
    }
  }

  @override
  void dispose() {
    _eased.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Asset manifest'inde iki fotoğraf da varsa fotoğraf moduna geçer.
  /// Manifest okunamazsa (ör. testler) sessizce çizime düşer.
  Future<void> _resolvePhotos() async {
    final id = widget.exercise.id;
    if (id.isEmpty) return;
    _assetsFuture ??= _loadAssetList();
    final assets = await _assetsFuture!;
    if (!mounted || widget.exercise.id != id) return;
    final start = 'assets/exercises/${id}_1.png';
    final end = 'assets/exercises/${id}_2.png';
    if (assets.contains(start) && assets.contains(end)) {
      setState(() => _photos = (start: start, end: end));
    }
  }

  static Future<Set<String>> _loadAssetList() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets().toSet();
    } catch (_) {
      return const <String>{};
    }
  }

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _pinnedPhase = _controller.value < 0.5 ? 0 : 1;
    }
  }

  void _pinPhase(int phase) {
    setState(() {
      _playing = false;
      _pinnedPhase = phase;
    });
    _controller.stop();
    _controller.animateTo(
      phase == 0 ? 0 : 1,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    final photos = _photos;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Açık temada daha koyu anatomi tonu kart zemininden daha iyi ayrışır.
    final muscle = isDark
        ? Color.lerp(AppColors.anatomyMuscle, AppColors.textMuted, 0.18)!
        : AppColors.anatomyBase;
    final colors = _FigureColors(
      muscle: muscle,
      skin: Color.lerp(muscle, AppColors.textMuted, isDark ? 0.18 : 0.30)!,
      gap: AppColors.surface,
      prop: AppColors.hairlineStrong,
      load: Color.lerp(AppColors.textMuted, AppColors.surface, 0.15)!,
      floor: AppColors.hairlineStrong,
      highlight: AppColors.activation,
      labelStyle: AppText.caption.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.activation,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return AppSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.lg,
        AppSpace.lg,
        AppSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'FORM ÖNİZLEME',
                  style: AppText.sectionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  _label,
                  style: AppText.caption.copyWith(color: AppColors.textMid),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
              if (widget.headerTrailing != null) ...[
                const SizedBox(width: AppSpace.sm),
                widget.headerTrailing!,
              ],
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Semantics(
            label:
                '${widget.exercise.name} form önizlemesi: $_label, '
                'başlangıç ve bitiş pozisyonları',
            image: true,
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photos == null)
                    _buildFigure(spec, colors)
                  else
                    _buildPhotos(photos, spec, colors),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: _GripIndicator(
                      grip: _grip,
                      mode: _handModeFor(_variant),
                      stance: _isStanceMode(_variant),
                      onBar: spec.props.any((p) => p.kind == _PropKind.bar),
                    ),
                  ),
                  if (photos == null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: SizedBox(
                        width: 92,
                        child: AppSegmentedControl<bool>(
                          values: const [true, false],
                          labelOf: (v) => v ? 'Ön' : 'Yan',
                          selected: _frontView,
                          onChanged: (v) => setState(() => _frontView = v),
                          height: 28,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          _FormCue(cue: _cue),
          const SizedBox(height: AppSpace.md),
          const Hairline(),
          const SizedBox(height: AppSpace.xs),
          SizedBox(
            height: 48,
            child: spec.isometric
                ? const _IsometricBadge()
                : Row(
                    children: [
                      IconButton(
                        onPressed: _togglePlay,
                        tooltip: _playing ? 'Durdur' : 'Oynat',
                        icon: Icon(
                          _playing
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline,
                          size: 20,
                        ),
                        color: AppColors.textMid,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      const Spacer(),
                      Flexible(
                        flex: 6,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 232),
                          child: AnimatedBuilder(
                            animation: _controller,
                            builder: (context, _) {
                              final phase = _playing
                                  ? (_controller.value < 0.5 ? 0 : 1)
                                  : _pinnedPhase;
                              return AppSegmentedControl<int>(
                                values: const [0, 1],
                                labelOf: (v) =>
                                    v == 0 ? '1 · Başlangıç' : '2 · Bitiş',
                                selected: phase,
                                onChanged: _pinPhase,
                                height: 34,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFigure(_Spec spec, _FigureColors colors) {
    return CustomPaint(
      painter: _FormPainter(
        animation: _eased,
        spec: spec,
        intensity: _intensity,
        colors: colors,
        front: _frontView,
        grip: _grip,
        topInset: 42,
        handMode: _handModeFor(_variant),
        variant: _variant,
        mirror: _alternates && _mirror,
        walk: _walking,
        live: _playing,
      ),
      size: Size.infinite,
    );
  }

  Widget _buildPhotos(
    ({String start, String end}) photos,
    _Spec spec,
    _FigureColors colors,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            photos.start,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => _buildFigure(spec, colors),
          ),
          FadeTransition(
            opacity: spec.isometric ? kAlwaysCompleteAnimation : _eased,
            child: Image.asset(
              photos.end,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Biyomekanik kalıplar ve varyantlar
// ---------------------------------------------------------------------------

enum _Category {
  verticalPull('Dikey Çekiş'),
  horizontalPull('Yatay Çekiş'),
  verticalPush('Dikey İtiş'),
  horizontalPush('Yatay İtiş'),
  dips('Dips'),
  squat('Çömelme'),
  hinge('Kalça Menteşesi'),
  armIsolation('Kol İzolasyon'),
  dynamicCore('Dinamik Karın'),
  isometric('İzometrik');

  const _Category(this.label);
  final String label;
}

enum _Variant {
  // Dikey çekiş
  pullUp,
  muscleUp,
  latPulldown,
  uprightRow,
  shrug,
  // Yatay çekiş
  bentRow,
  dbRow,
  seatedRow,
  facePull,
  rearFly,
  australianRow,
  // Dikey itiş
  overheadPress,
  dbShoulderPress,
  lateralRaise,
  pikePushUp,
  handstandPushUp,
  // Yatay itiş
  pushUp,
  inclinePushUp,
  kneePushUp,
  declinePushUp,
  pseudoPlanchePushUp,
  plancheLean,
  benchPress,
  inclineBenchPress,
  machineChestPress,
  flyHighToLow,
  flyMid,
  flyLowToHigh,
  // Dips
  dip,
  // Çömelme
  squat,
  backSquat,
  frontSquat,
  boxJump,
  lunge,
  bulgarianSplitSquat,
  pistolSquat,
  shrimpSquat,
  legPress,
  legExtension,
  calfRaise,
  seatedCalfRaise,
  // Kalça menteşesi
  deadlift,
  romanianDeadlift,
  backExtension,
  hipThrust,
  gluteBridge,
  legCurl,
  nordicCurl,
  // Kol izolasyon
  curl,
  dumbbellCurl,
  wristCurl,
  pushdown,
  skullCrusher,
  overheadExtension,
  // Dinamik karın
  crunch,
  cableCrunch,
  hangingLegRaise,
  abWheel,
  pallofPress,
  // İzometrik
  plank,
  sidePlank,
  hollowHold,
  archHold,
  lSit,
  supportHold,
  tuckPlanche,
  tuckFrontLever,
  frontLeverRaise,
  deadHang,
  pullUpHold,
  wallSit,
}

/// Katalogdaki 80 hareketin birebir eşlemesi.
const Map<String, _Variant> _idVariants = {
  // Kalistenik
  'incline_push_up': _Variant.inclinePushUp,
  'knee_push_up': _Variant.kneePushUp,
  'standard_push_up': _Variant.pushUp,
  'wide_push_up': _Variant.pushUp,
  'diamond_push_up': _Variant.pushUp,
  'decline_push_up': _Variant.declinePushUp,
  'pike_push_up': _Variant.pikePushUp,
  'dips_parallel_bar': _Variant.dip,
  'pseudo_planche_push_up': _Variant.pseudoPlanchePushUp,
  'handstand_push_up': _Variant.handstandPushUp,
  '90_degree_push_up': _Variant.pseudoPlanchePushUp,
  'australian_row': _Variant.australianRow,
  'chin_up_hold_top': _Variant.pullUpHold,
  'pull_up_hold_top': _Variant.pullUpHold,
  'standard_pull_up': _Variant.pullUp,
  'chin_up': _Variant.pullUp,
  'wide_grip_pull_up': _Variant.pullUp,
  'archer_pull_up': _Variant.pullUp,
  'tuck_front_lever': _Variant.tuckFrontLever,
  'front_lever_raise': _Variant.frontLeverRaise,
  'muscle_up': _Variant.muscleUp,
  'one_arm_pull_up': _Variant.pullUp,
  'wall_sit': _Variant.wallSit,
  'glute_bridge': _Variant.gluteBridge,
  'calf_raise': _Variant.calfRaise,
  'standard_squat': _Variant.squat,
  'lunge': _Variant.lunge,
  'bulgarian_split_squat': _Variant.bulgarianSplitSquat,
  'box_jump': _Variant.boxJump,
  'nordic_curl': _Variant.nordicCurl,
  'shrimp_squat': _Variant.shrimpSquat,
  'pistol_squat': _Variant.pistolSquat,
  'plank': _Variant.plank,
  'side_plank': _Variant.sidePlank,
  'hollow_body_hold': _Variant.hollowHold,
  'support_hold_parallel_bar': _Variant.supportHold,
  'l_sit_hold': _Variant.lSit,
  'tuck_planche': _Variant.tuckPlanche,
  'towel_dead_hang': _Variant.deadHang,
  'arch_body_hold': _Variant.archHold,
  // Vücut geliştirme
  'barbell_bench_press': _Variant.benchPress,
  'incline_dumbbell_press': _Variant.inclineBenchPress,
  'decline_bench_press': _Variant.benchPress,
  'high_to_low_cable_fly': _Variant.flyHighToLow,
  'low_to_high_cable_fly': _Variant.flyLowToHigh,
  'machine_chest_press': _Variant.machineChestPress,
  'overhead_press': _Variant.overheadPress,
  'seated_dumbbell_shoulder_press': _Variant.dbShoulderPress,
  'lateral_raise': _Variant.lateralRaise,
  'rear_delt_fly': _Variant.rearFly,
  'face_pull': _Variant.facePull,
  'upright_row': _Variant.uprightRow,
  'deadlift': _Variant.deadlift,
  'barbell_row': _Variant.bentRow,
  'lat_pulldown': _Variant.latPulldown,
  'seated_cable_row': _Variant.seatedRow,
  'single_arm_dumbbell_row': _Variant.dbRow,
  'barbell_shrug': _Variant.shrug,
  'back_extension': _Variant.backExtension,
  'barbell_curl': _Variant.curl,
  'hammer_curl': _Variant.dumbbellCurl,
  'incline_dumbbell_curl': _Variant.dumbbellCurl,
  'triceps_pushdown': _Variant.pushdown,
  'skull_crusher': _Variant.skullCrusher,
  'overhead_triceps_extension': _Variant.overheadExtension,
  'wrist_curl': _Variant.wristCurl,
  'back_squat': _Variant.backSquat,
  'front_squat': _Variant.frontSquat,
  'leg_press': _Variant.legPress,
  'romanian_deadlift': _Variant.romanianDeadlift,
  'hip_thrust': _Variant.hipThrust,
  'lying_leg_curl': _Variant.legCurl,
  'leg_extension': _Variant.legExtension,
  'standing_calf_raise': _Variant.calfRaise,
  'seated_calf_raise': _Variant.seatedCalfRaise,
  'walking_lunge': _Variant.lunge,
  'cable_crunch': _Variant.cableCrunch,
  'hanging_leg_raise': _Variant.hangingLegRaise,
  'ab_wheel_rollout': _Variant.abWheel,
  'pallof_press': _Variant.pallofPress,
};

/// Etiketin ikinci yarısı için hareket bazlı kısa adlar.
const Map<String, String> _idLabels = {
  'incline_push_up': 'Eğimli Şınav',
  'knee_push_up': 'Diz Şınavı',
  'standard_push_up': 'Şınav',
  'wide_push_up': 'Geniş Şınav',
  'diamond_push_up': 'Elmas Şınav',
  'decline_push_up': 'Decline Şınav',
  'pike_push_up': 'Pike Şınav',
  'dips_parallel_bar': 'Paralel Bar',
  'pseudo_planche_push_up': 'Pseudo Planche',
  'handstand_push_up': 'Amuda Kalkış Şınavı',
  '90_degree_push_up': '90° Şınav',
  'australian_row': 'Australian Row',
  'chin_up_hold_top': 'Chin-up Tutuş',
  'pull_up_hold_top': 'Barfiks Tutuş',
  'standard_pull_up': 'Barfiks',
  'chin_up': 'Chin-up',
  'wide_grip_pull_up': 'Geniş Barfiks',
  'archer_pull_up': 'Archer Barfiks',
  'tuck_front_lever': 'Tuck Front Lever',
  'front_lever_raise': 'Front Lever Raise',
  'muscle_up': 'Muscle-up',
  'one_arm_pull_up': 'Tek Kol Barfiks',
  'wall_sit': 'Duvar Oturuşu',
  'glute_bridge': 'Köprü',
  'calf_raise': 'Kalf',
  'standard_squat': 'Squat',
  'lunge': 'Hamle',
  'bulgarian_split_squat': 'Bulgarian Split Squat',
  'box_jump': 'Kutu Sıçrama',
  'nordic_curl': 'Nordic Curl',
  'shrimp_squat': 'Shrimp Squat',
  'pistol_squat': 'Pistol Squat',
  'plank': 'Plank',
  'side_plank': 'Yan Plank',
  'hollow_body_hold': 'Hollow',
  'support_hold_parallel_bar': 'Destek Tutuşu',
  'l_sit_hold': 'L-Sit',
  'tuck_planche': 'Tuck Planche',
  'towel_dead_hang': 'Havlu Asılı Kalma',
  'arch_body_hold': 'Arch',
  'barbell_bench_press': 'Bench Press',
  'incline_dumbbell_press': 'Incline Press',
  'decline_bench_press': 'Decline Press',
  'high_to_low_cable_fly': 'Cable Fly',
  'low_to_high_cable_fly': 'Cable Fly',
  'machine_chest_press': 'Chest Press',
  'overhead_press': 'Omuz Pres',
  'seated_dumbbell_shoulder_press': 'Dambıl Omuz Pres',
  'lateral_raise': 'Lateral Raise',
  'rear_delt_fly': 'Rear Delt Fly',
  'face_pull': 'Face Pull',
  'upright_row': 'Upright Row',
  'deadlift': 'Deadlift',
  'barbell_row': 'Barbell Row',
  'lat_pulldown': 'Lat Pulldown',
  'seated_cable_row': 'Cable Row',
  'single_arm_dumbbell_row': 'Tek Kol Row',
  'barbell_shrug': 'Shrug',
  'back_extension': 'Back Extension',
  'barbell_curl': 'Biceps Curl',
  'hammer_curl': 'Hammer Curl',
  'incline_dumbbell_curl': 'Incline Curl',
  'triceps_pushdown': 'Pushdown',
  'skull_crusher': 'Skull Crusher',
  'overhead_triceps_extension': 'Triceps Extension',
  'wrist_curl': 'Bilek Curl',
  'back_squat': 'Back Squat',
  'front_squat': 'Front Squat',
  'leg_press': 'Leg Press',
  'romanian_deadlift': 'RDL',
  'hip_thrust': 'Hip Thrust',
  'lying_leg_curl': 'Leg Curl',
  'leg_extension': 'Leg Extension',
  'standing_calf_raise': 'Kalf',
  'seated_calf_raise': 'Oturarak Kalf',
  'walking_lunge': 'Yürüyen Hamle',
  'cable_crunch': 'Cable Crunch',
  'hanging_leg_raise': 'Bacak Kaldırma',
  'ab_wheel_rollout': 'Ab Wheel',
  'pallof_press': 'Pallof Press',
};

_Variant _classify(Exercise exercise) {
  final byId = _idVariants[exercise.id];
  if (byId != null) return byId;
  return _classifyByName(exercise) ?? _fallbackVariant(exercise);
}

String _normalize(String s) => s
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('i̇', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[_\-]+'), ' ');

/// Katalog dışı hareketler (ör. Firestore'a sonradan eklenen kayıtlar) için
/// isim tabanlı eşleme (İngilizce + Türkçe anahtar kelimeler).
_Variant? _classifyByName(Exercise exercise) {
  final key = ' ${_normalize('${exercise.id} ${exercise.name}')} ';
  bool any(List<String> l) => l.any(key.contains);

  // Kalça açılı çekiş (L-Sit Pull-up) L-sit tutuşuna değil barfikse düşer.
  if (any([' l sit ']) && any(['pull up', 'pullup', 'chin up', 'barfiks'])) {
    return _Variant.pullUp;
  }

  // İzometrik tutuşlar
  if (any(['hold', 'tutus'])) {
    if (any(['chin', 'pull up', 'barfiks'])) return _Variant.pullUpHold;
    if (any(['hollow'])) return _Variant.hollowHold;
    if (any(['arch'])) return _Variant.archHold;
    if (any([' l sit '])) return _Variant.lSit;
    if (any(['support', 'destek'])) return _Variant.supportHold;
  }
  if (any(['superman'])) return _Variant.archHold;
  if (any(['dead hang', 'asili'])) return _Variant.deadHang;
  if (any(['side plank', 'yan plank'])) return _Variant.sidePlank;
  if (any(['plank'])) return _Variant.plank;
  if (any(['front lever'])) {
    return any(['raise']) ? _Variant.frontLeverRaise : _Variant.tuckFrontLever;
  }
  if (any(['planche lean'])) return _Variant.plancheLean;
  if (any(['planche'])) {
    return any(['push', 'sinav'])
        ? _Variant.pseudoPlanchePushUp
        : _Variant.tuckPlanche;
  }
  if (any([' l sit '])) return _Variant.lSit;
  if (any(['wall sit', 'duvar'])) return _Variant.wallSit;
  // Karın
  if (any(['leg raise', 'bacak kaldir', 'knee raise'])) {
    return _Variant.hangingLegRaise;
  }
  if (any(['ab wheel', 'rollout'])) return _Variant.abWheel;
  if (any(['pallof'])) return _Variant.pallofPress;
  if (any(['twist', 'bicycle', 'dragon flag'])) return _Variant.crunch;
  if (any(['cable crunch'])) return _Variant.cableCrunch;
  if (any(['crunch', 'sit up', 'mekik'])) return _Variant.crunch;
  // Bacak
  if (any(['calf', 'kalf', 'baldir'])) {
    return any(['seated', 'oturarak'])
        ? _Variant.seatedCalfRaise
        : _Variant.calfRaise;
  }
  if (any(['nordic'])) return _Variant.nordicCurl;
  if (any(['leg curl', 'hamstring curl'])) return _Variant.legCurl;
  if (any(['leg extension'])) return _Variant.legExtension;
  if (any(['leg press'])) return _Variant.legPress;
  if (any(['bulgarian', 'split squat'])) return _Variant.bulgarianSplitSquat;
  if (any(['pistol'])) return _Variant.pistolSquat;
  if (any(['shrimp'])) return _Variant.shrimpSquat;
  if (any(['lunge', 'hamle'])) return _Variant.lunge;
  if (any(['box jump', 'kutu'])) return _Variant.boxJump;
  if (any(['front squat'])) return _Variant.frontSquat;
  if (any(['back squat', 'barbell squat'])) return _Variant.backSquat;
  if (any(['squat', 'comel'])) return _Variant.squat;
  // Kalça
  if (any(['hip thrust'])) return _Variant.hipThrust;
  if (any(['bridge', 'kopru'])) return _Variant.gluteBridge;
  if (any(['romanian', 'rdl', 'good morning', 'stiff'])) {
    return _Variant.romanianDeadlift;
  }
  if (any(['deadlift'])) return _Variant.deadlift;
  if (any(['back extension', 'hyperextension'])) return _Variant.backExtension;
  // Kol
  if (any(['pushdown', 'push down'])) return _Variant.pushdown;
  if (any(['skull'])) return _Variant.skullCrusher;
  if (any(['triceps extension', 'overhead extension', 'kickback'])) {
    return _Variant.overheadExtension;
  }
  if (any(['wrist curl', 'bilek curl', 'bilek kivirma'])) {
    return _Variant.wristCurl;
  }
  if (any(['hammer', 'dumbbell curl', 'preacher'])) {
    return _Variant.dumbbellCurl;
  }
  if (any(['curl'])) return _Variant.curl;
  // Çekiş
  if (any(['muscle up'])) return _Variant.muscleUp;
  if (any(['pulldown', 'pull down'])) return _Variant.latPulldown;
  if (any(['pull up', 'pullup', 'chin up', 'chinup', 'barfiks'])) {
    return _Variant.pullUp;
  }
  if (any(['upright'])) return _Variant.uprightRow;
  if (any(['shrug'])) return _Variant.shrug;
  if (any(['face pull'])) return _Variant.facePull;
  if (any(['rear delt', 'reverse fly'])) return _Variant.rearFly;
  if (any(['australian', 'inverted row'])) return _Variant.australianRow;
  if (any(['cable row', 'seated row'])) return _Variant.seatedRow;
  if (any(['dumbbell row', 'single arm row'])) return _Variant.dbRow;
  if (any([' row', 'kurek'])) return _Variant.bentRow;
  // İtiş
  if (any(['dip'])) return _Variant.dip;
  if (any(['handstand', 'amuda'])) return _Variant.handstandPushUp;
  if (any(['pike'])) return _Variant.pikePushUp;
  if (any(['knee push', 'diz sinav'])) return _Variant.kneePushUp;
  if (any(['incline push', 'egimli sinav'])) return _Variant.inclinePushUp;
  if (any(['decline push'])) return _Variant.declinePushUp;
  if (any(['push up', 'pushup', 'sinav'])) return _Variant.pushUp;
  if (any(['lateral raise', 'front raise'])) return _Variant.lateralRaise;
  if (any([' fly', 'crossover', 'pec deck'])) {
    if (any(['low to high', 'low'])) return _Variant.flyLowToHigh;
    if (any(['high to low', 'high'])) return _Variant.flyHighToLow;
    return _Variant.flyMid;
  }
  if (any(['incline press', 'incline bench', 'incline dumbbell'])) {
    return _Variant.inclineBenchPress;
  }
  if (any(['chest press'])) return _Variant.machineChestPress;
  if (any(['bench'])) return _Variant.benchPress;
  if (any(['shoulder press', 'overhead press', 'military', 'omuz pres'])) {
    return any(['dumbbell'])
        ? _Variant.dbShoulderPress
        : _Variant.overheadPress;
  }
  return null;
}

/// İsimden çıkarılamazsa baskın kas kompartımanına göre varyant.
_Variant _fallbackVariant(Exercise exercise) {
  final weights = exercise.compartmentWeights;
  if (weights.isNotEmpty) {
    final top = weights.entries.reduce((a, b) => b.value > a.value ? b : a);
    switch (top.key) {
      case MuscleCompartment.upperChest:
      case MuscleCompartment.midChest:
      case MuscleCompartment.lowerChest:
        return _Variant.pushUp;
      case MuscleCompartment.anteriorDeltoid:
        return _Variant.overheadPress;
      case MuscleCompartment.lateralDeltoid:
        return _Variant.lateralRaise;
      case MuscleCompartment.posteriorDeltoid:
        return _Variant.rearFly;
      case MuscleCompartment.lats:
        return _Variant.pullUp;
      case MuscleCompartment.upperBackTraps:
        return _Variant.bentRow;
      case MuscleCompartment.lowerBack:
        return _Variant.backExtension;
      case MuscleCompartment.hamstrings:
        return _Variant.romanianDeadlift;
      case MuscleCompartment.glutes:
        return _Variant.gluteBridge;
      case MuscleCompartment.biceps:
      case MuscleCompartment.forearms:
        return _Variant.curl;
      case MuscleCompartment.triceps:
        return _Variant.pushdown;
      case MuscleCompartment.quads:
        return _Variant.squat;
      case MuscleCompartment.calves:
        return _Variant.calfRaise;
      case MuscleCompartment.core:
        return _Variant.crunch;
      case MuscleCompartment.obliques:
        return _Variant.sidePlank;
    }
  }
  final groups = exercise.targetMuscleGroups;
  if (groups.isEmpty) return _Variant.plank;
  switch (groups.first) {
    case MuscleGroup.chest:
      return _Variant.pushUp;
    case MuscleGroup.back:
      return _Variant.pullUp;
    case MuscleGroup.shoulders:
      return _Variant.overheadPress;
    case MuscleGroup.biceps:
      return _Variant.curl;
    case MuscleGroup.triceps:
      return _Variant.pushdown;
    case MuscleGroup.core:
      return _Variant.crunch;
    case MuscleGroup.quads:
    case MuscleGroup.legs:
      return _Variant.squat;
    case MuscleGroup.hamstrings:
      return _Variant.romanianDeadlift;
    case MuscleGroup.glutes:
      return _Variant.gluteBridge;
    case MuscleGroup.calves:
      return _Variant.calfRaise;
  }
}

// ---------------------------------------------------------------------------
// Kas bölgeleri (silüet parçaları) ve yoğunlukları
// ---------------------------------------------------------------------------

enum _Part {
  /// Yan karın (oblik); yalnızca yan plank gibi lateral hareketlerde
  /// zemine bakan gövde kenarında çizilir.
  oblique,
  pec,
  delt,
  traps,
  lats,
  lowerBack,
  abs,
  upperArm,
  forearm,
  glute,
  thigh,
  calf,
}

_Part _partOf(MuscleCompartment c) {
  switch (c) {
    case MuscleCompartment.upperChest:
    case MuscleCompartment.midChest:
    case MuscleCompartment.lowerChest:
      return _Part.pec;
    case MuscleCompartment.anteriorDeltoid:
    case MuscleCompartment.lateralDeltoid:
    case MuscleCompartment.posteriorDeltoid:
      return _Part.delt;
    case MuscleCompartment.lats:
      return _Part.lats;
    case MuscleCompartment.upperBackTraps:
      return _Part.traps;
    case MuscleCompartment.lowerBack:
      return _Part.lowerBack;
    case MuscleCompartment.biceps:
    case MuscleCompartment.triceps:
      return _Part.upperArm;
    case MuscleCompartment.forearms:
      return _Part.forearm;
    case MuscleCompartment.quads:
    case MuscleCompartment.hamstrings:
      return _Part.thigh;
    case MuscleCompartment.glutes:
      return _Part.glute;
    case MuscleCompartment.calves:
      return _Part.calf;
    case MuscleCompartment.core:
    // Yan karın şekli yalnızca lateral hareketlerde ayrıca çizilir.
    case MuscleCompartment.obliques:
      return _Part.abs;
  }
}

List<_Part> _partsOfGroup(MuscleGroup g) {
  switch (g) {
    case MuscleGroup.chest:
      return const [_Part.pec];
    case MuscleGroup.back:
      return const [_Part.lats, _Part.traps];
    case MuscleGroup.shoulders:
      return const [_Part.delt];
    case MuscleGroup.biceps:
    case MuscleGroup.triceps:
      return const [_Part.upperArm];
    case MuscleGroup.core:
      return const [_Part.abs];
    case MuscleGroup.quads:
    case MuscleGroup.hamstrings:
      return const [_Part.thigh];
    case MuscleGroup.legs:
      return const [_Part.thigh, _Part.calf];
    case MuscleGroup.glutes:
      return const [_Part.glute];
    case MuscleGroup.calves:
      return const [_Part.calf];
  }
}

/// Parça yoğunlukları (0–1, en baskın parça 1).
Map<_Part, double> _partIntensities(Exercise exercise) {
  final base = _baseIntensities(exercise);
  // Varyasyon vurgusu: chin-up pazıyı, barfiks / pulldown kanatları öne
  // çıkarır.
  final key = _normalize('${exercise.id} ${exercise.name}');
  if (key.contains('side plank') || key.contains('yan plank')) {
    // Yan plank: alt taraftaki oblikler baskın, rectus ikincil.
    return {
      ...base,
      _Part.oblique: 1.0,
      _Part.abs: math.min(base[_Part.abs] ?? 0, 0.4),
      _Part.pec: 0,
    };
  }
  if (key.contains('chin')) {
    return {...base, _Part.upperArm: 1.0};
  }
  if (key.contains('hammer') || key.contains('cekic')) {
    // Çekiç tutuş: brakiyoradiyal / önkol pazı kadar belirgin.
    return {...base, _Part.forearm: 1.0};
  }
  if (key.contains('pull up') ||
      key.contains('pulldown') ||
      key.contains('wide grip')) {
    return {...base, _Part.lats: 1.0};
  }
  return base;
}

Map<_Part, double> _baseIntensities(Exercise exercise) {
  final totals = <_Part, double>{};
  if (exercise.compartmentWeights.isNotEmpty) {
    exercise.compartmentWeights.forEach((c, w) {
      if (w > 0) totals.update(_partOf(c), (v) => v + w, ifAbsent: () => w);
    });
  } else {
    for (final g in exercise.targetMuscleGroups) {
      final r = (exercise.muscleRatings[g] ?? 1).toDouble();
      for (final p in _partsOfGroup(g)) {
        totals.update(p, (v) => math.max(v, r), ifAbsent: () => r);
      }
    }
  }
  if (totals.isEmpty) return const {};
  final top = totals.values.reduce(math.max);
  if (top <= 0) return const {};
  return {
    for (final e in totals.entries)
      e.key: (e.value / top).clamp(0.0, 1.0).toDouble(),
  };
}

// ---------------------------------------------------------------------------
// Poz modeli ve kinematik
// ---------------------------------------------------------------------------

/// Uzuv uzunlukları (figür birimi; ayakta boy ≈ 0.9).
abstract final class _L {
  static const torso = 0.30;
  static const neck = 0.05;
  static const head = 0.058;
  static const upperArm = 0.16;
  static const forearm = 0.15;
  static const thigh = 0.23;
  static const shin = 0.22;
  static const foot = 0.075;
}

/// Bir faz pozu. Açılar derece; 0 = sağ, 90 = aşağı (ekran koordinatı).
class _Pose {
  const _Pose({
    required this.hip,
    required this.torso,
    this.head,
    required this.hand,
    this.handRel = false,
    this.elbow = const Offset(0, 1),
    this.hand2,
    this.elbow2,
    required this.ankle,
    this.knee = const Offset(1, 0),
    this.foot = 0,
    this.ankle2,
    this.knee2,
    this.foot2,
    this.lift = 0,
    this.kneePivot,
    this.elbowPivot,
    this.wrist = 0,
  });

  final Offset hip;
  final double torso;

  /// Baş yönü; null ise gövdeyle aynı.
  final double? head;

  /// Yakın el bileği hedefi (dünya ya da [handRel] ise omza göre).
  final Offset hand;
  final bool handRel;

  /// Dirseğin bükülme yönü ipucu.
  final Offset elbow;

  /// Uzak kol hedefi (aynı koordinat sisteminde); null ise yakın kolla aynı.
  final Offset? hand2;
  final Offset? elbow2;

  final Offset ankle;
  final Offset knee;
  final double foot;

  /// Uzak bacak; null ise yakın bacakla aynı.
  final Offset? ankle2;
  final Offset? knee2;
  final double? foot2;

  /// Omuz elevasyonu (shrug / skapular aktivasyon).
  final double lift;

  /// Sabit diz menteşesi (dünya koordinatı): iki fazda da doluysa ara
  /// karelerde ayak bileği bu nokta etrafında açısal döner (leg curl / leg
  /// extension); diz yerinden oynamaz.
  final Offset? kneePivot;

  /// Sabit dirsek menteşesi ([hand] ile aynı koordinat sisteminde): el
  /// bileği bu nokta etrafında açısal döner (incline curl).
  final Offset? elbowPivot;

  /// El bileği açısı (derece): el, önkol ekseninden bu kadar döner (ekran
  /// koordinatında + saat yönü; yüzü sağa bakan sporcuda + el aşağı,
  /// − el yukarı). Yalnızca bilek curl'de sıfırdan farklıdır.
  final double wrist;

  /// Yakın ve uzak bacak yer değiştirir (alternatif hamle).
  _Pose swappedLegs() {
    final a2 = ankle2;
    if (a2 == null) return this;
    return _Pose(
      hip: hip,
      torso: torso,
      head: head,
      hand: hand,
      handRel: handRel,
      elbow: elbow,
      hand2: hand2,
      elbow2: elbow2,
      ankle: a2,
      knee: knee2 ?? knee,
      foot: foot2 ?? foot,
      ankle2: ankle,
      knee2: knee,
      foot2: foot,
      lift: lift,
    );
  }

  /// Tüm dünya koordinatlarını [d] kadar öteler.
  _Pose translated(Offset d) => _Pose(
    hip: hip + d,
    torso: torso,
    head: head,
    hand: handRel ? hand : hand + d,
    handRel: handRel,
    elbow: elbow,
    hand2: hand2 == null ? null : (handRel ? hand2 : hand2! + d),
    elbow2: elbow2,
    ankle: ankle + d,
    knee: knee,
    foot: foot,
    ankle2: ankle2 == null ? null : ankle2! + d,
    knee2: knee2,
    foot2: foot2,
    lift: lift,
  );

  /// Uzak kola kendi hedefini verir (ör. tek kol barfikste serbest kol).
  _Pose withFarHand(Offset hand2, {Offset elbow2 = const Offset(0.3, 1)}) =>
      _Pose(
        hip: hip,
        torso: torso,
        head: head,
        hand: hand,
        handRel: handRel,
        elbow: elbow,
        hand2: hand2,
        elbow2: elbow2,
        ankle: ankle,
        knee: knee,
        foot: foot,
        ankle2: ankle2,
        knee2: knee2,
        foot2: foot2,
        lift: lift,
      );

  /// Bacak hedefini değiştirir (uzak bacak yakın bacağı izler).
  _Pose withLeg({required Offset ankle, Offset? knee, double? foot}) => _Pose(
    hip: hip,
    torso: torso,
    head: head,
    hand: hand,
    handRel: handRel,
    elbow: elbow,
    hand2: hand2,
    elbow2: elbow2,
    ankle: ankle,
    knee: knee ?? this.knee,
    foot: foot ?? this.foot,
    lift: lift,
  );

  static _Pose lerp(_Pose a, _Pose b, double t) {
    Offset l(Offset x, Offset y) => Offset.lerp(x, y, t)!;
    Offset? ln(Offset? x, Offset? y) =>
        x == null || y == null ? (x ?? y) : Offset.lerp(x, y, t);
    // Menteşe etrafında açısal enterpolasyon: uzuv ucu pivottan sabit
    // uzaklıkta döner (doğrusal ara değer pivotu kaydırırdı).
    Offset hinge(Offset? pa, Offset? pb, Offset x, Offset y) {
      if (pa == null || pb == null) return l(x, y);
      final p = l(pa, pb);
      final va = x - pa;
      final vb = y - pb;
      final ang = _lerpAngle(_angleOf(va), _angleOf(vb), t);
      final r = va.distance + (vb.distance - va.distance) * t;
      return p + _polar(ang, r);
    }

    final pivoted = a.kneePivot != null && b.kneePivot != null;
    final elbowHinge = a.elbowPivot != null && b.elbowPivot != null;
    return _Pose(
      hip: l(a.hip, b.hip),
      torso: _lerpAngle(a.torso, b.torso, t),
      head: _lerpAngle(a.head ?? a.torso, b.head ?? b.torso, t),
      hand: hinge(a.elbowPivot, b.elbowPivot, a.hand, b.hand),
      handRel: a.handRel,
      elbow: l(a.elbow, b.elbow),
      hand2: ln(a.hand2, b.hand2),
      elbow2: ln(a.elbow2, b.elbow2),
      ankle: hinge(a.kneePivot, b.kneePivot, a.ankle, b.ankle),
      knee: l(a.knee, b.knee),
      foot: _lerpAngle(a.foot, b.foot, t),
      ankle2: ln(a.ankle2, b.ankle2),
      knee2: ln(a.knee2, b.knee2),
      foot2: a.foot2 == null || b.foot2 == null
          ? (a.foot2 ?? b.foot2)
          : _lerpAngle(a.foot2!, b.foot2!, t),
      lift: a.lift + (b.lift - a.lift) * t,
      kneePivot: pivoted ? l(a.kneePivot!, b.kneePivot!) : null,
      elbowPivot: elbowHinge ? l(a.elbowPivot!, b.elbowPivot!) : null,
      wrist: a.wrist + (b.wrist - a.wrist) * t,
    );
  }
}

double _lerpAngle(double a, double b, double t) {
  var d = (b - a) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return a + d * t;
}

Offset _polar(double deg, double len) {
  final r = deg * math.pi / 180;
  return Offset(math.cos(r) * len, math.sin(r) * len);
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

Offset _unit(Offset v) =>
    v.distance < 1e-9 ? const Offset(1, 0) : v / v.distance;

/// Saat yönünde dik vektör (ekran koordinatı): yukarı → sağ.
Offset _perp(Offset u) => Offset(-u.dy, u.dx);

/// 2B vektörel çarpım (z bileşeni); ekran koordinatında (y aşağı) pozitif
/// değer saat yönünde dönüş demektir.
double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

/// Eklemin iç açısı en az [deg] olacak şekilde kök–uç minimum mesafesi.
double _minReach(double a, double b, double deg) =>
    math.sqrt(a * a + b * b - 2 * a * b * math.cos(deg * math.pi / 180));

/// Anatomik eklem kısıtları.
abstract final class _Joint {
  /// Dirsek iç açısı alt sınırı (üst kolun içine katlanmaz).
  static const elbowMin = 35.0;

  /// Diz iç açısı alt sınırı.
  static const kneeMin = 25.0;
}

/// İki kemikli analitik IK. Kemik boyları [a] ve [b] her karede tam
/// korunur; hedef, eklemin iç açısı [minInner] ile 180° arasında kalacak
/// biçimde kısıtlanır (aşırı gerilme / katlanma yok).
///
/// Orta eklem (dirsek / diz) iki olası çözümden **anatomik bükülme yönüne**
/// göre seçilir: `cross(kök→eklem, eklem→uç) × flexSign ≥ 0`. Böylece
/// ara karelerde eklem ters yöne kırılamaz. [hint] yalnızca kök ile hedef
/// çakıştığında yön vermek için kullanılır. Dönüş: (orta eklem, uç nokta).
(Offset, Offset) _ik(
  Offset root,
  Offset target,
  double a,
  double b,
  Offset hint, {
  required double flexSign,
  double minInner = 0,
}) {
  var d = target - root;
  if (d.distance < 1e-6) d = hint;
  final dir = d / d.distance;
  final lo = math.max((a - b).abs() + 1e-4, _minReach(a, b, minInner));
  final dist = d.distance.clamp(lo, a + b - 1e-4);
  final cosA = ((a * a + dist * dist - b * b) / (2 * a * dist)).clamp(
    -1.0,
    1.0,
  );
  final alpha = math.acos(cosA);
  final base = math.atan2(dir.dy, dir.dx);
  final end = root + dir * dist;
  final j1 = root + Offset(math.cos(base + alpha), math.sin(base + alpha)) * a;
  final j2 = root + Offset(math.cos(base - alpha), math.sin(base - alpha)) * a;
  final s1 = _cross(j1 - root, end - j1) * flexSign;
  final s2 = _cross(j2 - root, end - j2) * flexSign;
  final joint = s1 >= s2 ? j1 : j2;
  return (joint, end);
}

class _Arm {
  const _Arm(this.shoulder, this.elbow, this.wrist);
  final Offset shoulder;
  final Offset elbow;
  final Offset wrist;
}

class _Leg {
  const _Leg(this.hip, this.knee, this.ankle, this.toe);
  final Offset hip;
  final Offset knee;
  final Offset ankle;
  final Offset toe;
}

/// Uzak uzuvların derinlik kayması (yan görünümde hafif arkada).
const Offset _depth = Offset(-0.014, -0.008);

class _Skeleton {
  _Skeleton._({
    required this.hip,
    required this.shoulder,
    required this.torsoDir,
    required this.headDir,
    required this.headCenter,
    required this.arm,
    required this.farArm,
    required this.leg,
    required this.farLeg,
    required this.farArmFree,
    required this.farLegFree,
    this.wrist = 0,
  });

  /// [facing]: sporcunun gövde yönü (+1 / -1; bkz. [_Spec.facing]). Dirsek
  /// fleksiyonu `-facing`, diz fleksiyonu `+facing` yönündedir.
  factory _Skeleton.from(_Pose p, [double facing = 1]) {
    final torsoDir = _polar(p.torso, 1);
    final shoulder = p.hip + torsoDir * (_L.torso + p.lift);
    final headDir = _polar(p.head ?? p.torso, 1);
    final headCenter = shoulder + headDir * (_L.neck + _L.head);

    _Arm arm(Offset root, Offset target, Offset hint) {
      final t = p.handRel ? shoulder + target : target;
      final (elbow, wrist) = _ik(
        root,
        t,
        _L.upperArm,
        _L.forearm,
        hint,
        flexSign: -facing,
        minInner: _Joint.elbowMin,
      );
      return _Arm(root, elbow, wrist);
    }

    _Leg leg(Offset root, Offset target, Offset hint, double foot) {
      final (knee, ankle) = _ik(
        root,
        target,
        _L.thigh,
        _L.shin,
        hint,
        flexSign: facing,
        minInner: _Joint.kneeMin,
      );
      return _Leg(root, knee, ankle, ankle + _polar(foot, _L.foot));
    }

    final near = arm(shoulder, p.hand, p.elbow);
    final farShoulder = shoulder + _depth;
    final far = p.hand2 == null
        ? _Arm(farShoulder, near.elbow + _depth, near.wrist + _depth)
        : arm(farShoulder, p.hand2!, p.elbow2 ?? p.elbow);
    final nearLeg = leg(p.hip, p.ankle, p.knee, p.foot);
    final farHip = p.hip + _depth;
    final farLeg = p.ankle2 == null
        ? _Leg(
            farHip,
            nearLeg.knee + _depth,
            nearLeg.ankle + _depth,
            nearLeg.toe + _depth,
          )
        : leg(farHip, p.ankle2!, p.knee2 ?? p.knee, p.foot2 ?? p.foot);

    return _Skeleton._(
      hip: p.hip,
      shoulder: shoulder,
      torsoDir: torsoDir,
      headDir: headDir,
      headCenter: headCenter,
      arm: near,
      farArm: far,
      leg: nearLeg,
      farLeg: farLeg,
      farArmFree: p.hand2 != null,
      farLegFree: p.ankle2 != null,
      wrist: p.wrist,
    );
  }

  /// Kolları dışarıdan verilen (ör. 3B çözülmüş açış) kollarla değiştirir.
  _Skeleton withArms(_Arm near, _Arm far) => _Skeleton._(
    hip: hip,
    shoulder: shoulder,
    torsoDir: torsoDir,
    headDir: headDir,
    headCenter: headCenter,
    arm: near,
    farArm: far,
    leg: leg,
    farLeg: farLeg,
    farArmFree: farArmFree,
    farLegFree: farLegFree,
    wrist: wrist,
  );

  final Offset hip;
  final Offset shoulder;
  final Offset torsoDir;
  final Offset headDir;
  final Offset headCenter;
  final _Arm arm;
  final _Arm farArm;
  final _Leg leg;
  final _Leg farLeg;

  /// Uzak kol / bacak yakın uzvun kopyası değil, kendi hedefine sahip.
  final bool farArmFree;
  final bool farLegFree;

  /// El bileği açısı (bkz. [_Pose.wrist]).
  final double wrist;

  /// Elin (avuç) doğrultusu: önkol ekseni, bilek açısı kadar döndürülmüş.
  Offset handDir(_Arm a) {
    final fore = _unit(a.wrist - a.elbow);
    if (wrist == 0) return fore;
    final r = wrist * math.pi / 180;
    final c = math.cos(r), sn = math.sin(r);
    return Offset(fore.dx * c - fore.dy * sn, fore.dx * sn + fore.dy * c);
  }

  Iterable<Offset> get points sync* {
    const r = Offset(_L.head + 0.01, _L.head + 0.01);
    const body = Offset(0.07, 0.07);
    yield hip + body;
    yield hip - body;
    yield shoulder + body;
    yield shoulder - body;
    yield headCenter + r;
    yield headCenter - r;
    for (final a in [arm, farArm]) {
      yield a.elbow;
      yield a.wrist;
      if (wrist != 0) yield a.wrist + handDir(a) * 0.07;
    }
    for (final l in [leg, farLeg]) {
      yield l.knee;
      yield l.ankle;
      yield l.toe;
    }
  }
}

// ---------------------------------------------------------------------------
// Ekipman ve yükler
// ---------------------------------------------------------------------------

enum _PropKind { bar, parallelBars, bench, box, wall, pad, towel }

/// Arka plandaki sade ekipman çizgileri.
class _Prop {
  const _Prop.bar(this.a) : kind = _PropKind.bar, b = Offset.zero, w = 0;

  /// [a] tutuş noktası, [w] bar yarı uzunluğu, [b].dy direklerin bittiği y.
  const _Prop.parallelBars(this.a, this.w, this.b)
    : kind = _PropKind.parallelBars;

  /// [a]–[b] sehpa üst yüzeyi (eğimli olabilir), [w] kalınlık.
  const _Prop.bench(this.a, this.b) : kind = _PropKind.bench, w = 0.03;

  const _Prop.box(this.a, this.b) : kind = _PropKind.box, w = 0;

  /// [a]–[b] duvar çizgisi.
  const _Prop.wall(this.a, this.b) : kind = _PropKind.wall, w = 0;

  /// [a]–[b] kalın ped çizgisi (sırt ya da ayak dayama).
  const _Prop.pad(this.a, this.b, {this.w = 0.03}) : kind = _PropKind.pad;

  /// Bardan ([a]) aşağı sarkan kumaş havlu şeridi; alt ucu [b].
  const _Prop.towel(this.a, this.b) : kind = _PropKind.towel, w = 0.042;

  final _PropKind kind;
  final Offset a;
  final Offset b;
  final double w;
}

enum _Load {
  none,
  dumbbell,
  barbell,
  barbellBack,
  barbellFront,
  barbellHip,
  plateKnee,
  wheel,
  handle,
  footPlate,

  /// Aşil / ayak bileği arkasındaki silindir ped + makine kolu (leg curl).
  rollerBack,

  /// Kaval kemiği alt ucunun önündeki silindir ped + makine kolu (leg
  /// extension).
  rollerFront,
}

// ---------------------------------------------------------------------------
// Varyant tanımları (Faz 1 → Faz 2)
// ---------------------------------------------------------------------------

enum _KeyJoint { elbow, shoulder, hip, knee, ankle, wrist }

class _Spec {
  const _Spec({
    required this.category,
    required this.label,
    required this.start,
    required this.end,
    required this.keyJoint,
    this.facing = 1,
    this.floor = true,
    this.props = const [],
    this.load = _Load.none,
    this.cable,
  });

  final _Category category;
  final String label;
  final _Pose start;
  final _Pose end;
  final _KeyJoint keyJoint;

  /// Göğsün gövde eksenine göre tarafı (+1: saat yönü dik). Sırtüstü ve
  /// başı sağda yatan pozlarda -1.
  final double facing;
  final bool floor;
  final List<_Prop> props;
  final _Load load;

  /// Kablo makarası (el bileğinden buraya kablo çizilir).
  final Offset? cable;

  bool get isometric => category == _Category.isometric;

  _Spec copyWith({
    String? label,
    _Pose? start,
    _Pose? end,
    List<_Prop>? props,
  }) => _Spec(
    category: category,
    label: label ?? this.label,
    start: start ?? this.start,
    end: end ?? this.end,
    keyJoint: keyJoint,
    facing: facing,
    floor: floor,
    props: props ?? this.props,
    load: load,
    cable: cable,
  );
}

const double _floorY = 0.915;

const _hipStand = Offset(0.60, 0.46);
const _ankleStand = Offset(0.60, 0.90);
const _handHang = Offset(0.01, 0.305);
const _bar = Offset(0.70, 0.10);

// Makine menteşeleri: kalça → diz uyluk boyu kadar (diz tam pivotta).
const _legExtHip = Offset(0.48, 0.62);
const _legExtKnee = Offset(0.48 + _L.thigh, 0.62);
const _legCurlHip = Offset(0.50, 0.80);
const _legCurlKnee = Offset(0.50 - _L.thigh, 0.80);

_Pose _stand({
  required Offset hand,
  bool handRel = false,
  Offset elbow = const Offset(0, 1),
  double lift = 0,
}) => _Pose(
  hip: _hipStand,
  torso: -90,
  hand: hand,
  handRel: handRel,
  elbow: elbow,
  ankle: _ankleStand,
  lift: lift,
);

const _hangPose = _Pose(
  hip: Offset(0.70, 0.71),
  torso: -90,
  hand: _bar,
  elbow: Offset(0.3, 1),
  ankle: Offset(0.68, 1.15),
  foot: 70,
);

// Çene bar üstünde, eller köprücük / omuz hizasında; dirsek iç açısı ≥35°
// için omuz barın biraz arkasında.
const _pullTopPose = _Pose(
  hip: Offset(0.546, 0.41),
  torso: -78,
  head: -95,
  hand: _bar,
  elbow: Offset(0.3, 1),
  ankle: Offset(0.476, 0.835),
  knee: Offset(1, 0.2),
  foot: 70,
);

const _pushTopPose = _Pose(
  hip: Offset(0.675, 0.714),
  torso: -19,
  hand: Offset(0.88, 0.905),
  elbow: Offset(-1, -0.3),
  ankle: Offset(0.25, 0.86),
  knee: Offset(0, -1),
  foot: 100,
);

const _pushBottomPose = _Pose(
  hip: Offset(0.699, 0.829),
  torso: -4,
  hand: Offset(0.88, 0.905),
  elbow: Offset(-1, -0.4),
  ankle: Offset(0.25, 0.86),
  knee: Offset(0, -1),
  foot: 100,
);

// ---------------------------------------------------------------------------
// Varyasyon kinematiği (FormKinematics → yan görünüm pozları)
// ---------------------------------------------------------------------------

/// Zemin itişlerinde ayak bileği yüksekliği ve uzuv / gövde uzunlukları.
const double _pushAnkleY = 0.86;
const double _legLen = _L.thigh + _L.shin - 1e-4;
const double _bodyLen = _L.torso + _legLen;

/// Tepede omuz–bilek mesafesi (dirsek iç açısını belirler).
const double _pushReachTop = 0.2996;

double _rad(double deg) => deg * math.pi / 180;
double _angleOf(Offset v) => math.atan2(v.dy, v.dx) * 180 / math.pi;

/// Ekran koordinatında [deg] derece döndürme (negatif: saat yönünün tersi,
/// sağa bakan figürde baş yukarı).
Offset _rotVec(Offset v, double deg) {
  final r = _rad(deg);
  final c = math.cos(r);
  final s = math.sin(r);
  return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
}

Offset _rotAbout(Offset p, Offset pivot, double deg) =>
    pivot + _rotVec(p - pivot, deg);

_Pose _rotatePose(_Pose p, Offset pivot, double deg) {
  Offset r(Offset o) => _rotAbout(o, pivot, deg);
  Offset? rn(Offset? o) => o == null ? null : r(o);
  Offset? vn(Offset? o) => o == null ? null : _rotVec(o, deg);
  return _Pose(
    hip: r(p.hip),
    torso: p.torso + deg,
    head: p.head == null ? null : p.head! + deg,
    hand: p.handRel ? _rotVec(p.hand, deg) : r(p.hand),
    handRel: p.handRel,
    elbow: _rotVec(p.elbow, deg),
    hand2: p.hand2 == null
        ? null
        : (p.handRel ? _rotVec(p.hand2!, deg) : r(p.hand2!)),
    elbow2: vn(p.elbow2),
    ankle: r(p.ankle),
    knee: _rotVec(p.knee, deg),
    foot: p.foot + deg,
    ankle2: rn(p.ankle2),
    knee2: vn(p.knee2),
    foot2: p.foot2 == null ? null : p.foot2! + deg,
    lift: p.lift,
  );
}

/// Eğimli varyasyon: zemin itişini [pitch] derece döndürür (+ baş yukarı:
/// ayaklar zeminde, eller yükseltide; − ayaklar yukarı: eller zeminde,
/// ayaklar yükseltide). Kol–gövde ilişkisi korunur; temas eden uçta sade bir
/// platform çizilir.
_Spec _pitchedSpec(_Spec base, double pitch, {String? label}) {
  if (pitch == 0) return base.copyWith(label: label);
  final headUp = pitch > 0;
  final pivot = headUp ? base.start.ankle : base.start.hand;
  // Sağa bakan figürde baş yukarı = ekranda saat yönünün tersi.
  final deg = -pitch * base.facing;
  final start = _rotatePose(base.start, pivot, deg);
  final end = _rotatePose(base.end, pivot, deg);
  final _Prop platform;
  if (headUp) {
    final h = start.hand;
    platform = _Prop.box(
      Offset(h.dx - 0.08, h.dy + 0.01),
      Offset(h.dx + 0.14, _floorY),
    );
  } else {
    final a = start.ankle;
    final toeY = a.dy + math.sin(_rad(start.foot)) * _L.foot;
    platform = _Prop.box(
      Offset(a.dx - 0.14, math.max(a.dy + 0.03, toeY + 0.004)),
      Offset(a.dx + 0.10, _floorY),
    );
  }
  return base.copyWith(
    label: label,
    start: start,
    end: end,
    props: [...base.props, platform],
  );
}

/// İki çemberin kesişimi; [from] → [to] doğrusunun üst tarafındaki çözüm.
Offset _circleMeet(
  Offset c0,
  double r0,
  Offset c1,
  double r1, {
  required Offset from,
  required Offset to,
}) {
  final d = math.max(1e-9, (c1 - c0).distance);
  final a = (r0 * r0 - r1 * r1 + d * d) / (2 * d);
  final h = math.sqrt(math.max(0.0, r0 * r0 - a * a));
  final u = (c1 - c0) / d;
  final m = c0 + u * a;
  final p = _perp(u) * h;
  final s1 = m + p;
  final s2 = m - p;
  return _cross(to - from, s1 - from) < _cross(to - from, s2 - from) ? s1 : s2;
}

/// Düz gövdeli (plank) itiş pozu: ayak bileği → omuz düz çizgi.
_Pose _plankPose(
  Offset ankle,
  Offset shoulder,
  Offset hand, {
  required Offset elbow,
  required double foot,
  double? head,
}) {
  final hip = ankle + _unit(shoulder - ankle) * _legLen;
  return _Pose(
    hip: hip,
    torso: _angleOf(shoulder - hip),
    head: head,
    hand: hand,
    elbow: elbow,
    ankle: ankle,
    knee: const Offset(0, -1),
    foot: foot,
  );
}

/// Öne eğilmeli (lean) zemin itişi: Başlangıçta omuz el bileğinin [lean]
/// önünde, kollar [reachTop] uzunluğunda; ayak bileği zeminde ve gövde düz.
/// Bitişte omuz–bilek mesafesi [reachBottom] olur (ayak ve el sabit).
_Spec _floorPushSpec({
  required _Category category,
  required String label,
  required double lean,
  double reachTop = _pushReachTop,
  double reachBottom = 0.215,
  Offset elbowTop = const Offset(-1, -0.2),
  Offset elbowBottom = const Offset(-1, -0.2),
  double foot = 70,
  bool hold = false,
}) {
  const hand = Offset(0.78, 0.905);
  final top =
      hand + Offset(lean, -math.sqrt(reachTop * reachTop - lean * lean));
  final rise = (_pushAnkleY - top.dy) / _bodyLen;
  final beta = math.asin(rise.clamp(-1.0, 1.0));
  final ankle = top - Offset(math.cos(beta), -math.sin(beta)) * _bodyLen;
  final start = _plankPose(ankle, top, hand, elbow: elbowTop, foot: foot);
  if (hold) {
    return _Spec(
      category: category,
      label: label,
      keyJoint: _KeyJoint.elbow,
      start: start,
      end: start,
    );
  }
  final bottom = _circleMeet(
    hand,
    reachBottom,
    ankle,
    _bodyLen,
    from: ankle,
    to: hand,
  );
  return _Spec(
    category: category,
    label: label,
    keyJoint: _KeyJoint.elbow,
    start: start,
    end: _plankPose(ankle, bottom, hand, elbow: elbowBottom, foot: foot),
  );
}

/// Ters-V (pike) itiş: eller zeminde sabit; Başlangıçta kollar gergin, kalça
/// yukarıda. Bitişte dirsekler bükülür, gövde ekseni yatayla [axis] derece
/// olur ve baş iki elin hafif önüne iner (tripod). [elevated] ise ayaklar
/// yükseltide ve eksen dikleşir.
_Spec _pikeSpec(double axis, {required bool elevated}) {
  const hand = Offset(0.83, 0.905);
  // Dipte baş merkezi: ellerin ~0.045 önünde, alt kenarı zeminin hemen üstünde.
  const headEnd = Offset(0.875, 0.845);
  final shoulderEnd = headEnd - _polar(axis, _L.neck + _L.head);
  const reachTop = _L.upperArm + _L.forearm - 0.004;
  const legs = _legLen * 0.995;
  final torsoEnd = axis;
  final torsoStart = axis - 9;
  final hipEnd = shoulderEnd - _polar(torsoEnd, _L.torso);
  final ankleY = elevated ? 0.68 : _pushAnkleY;
  final dy = ankleY - hipEnd.dy;
  final ankle = Offset(
    hipEnd.dx - math.sqrt(math.max(0.0, legs * legs - dy * dy)),
    ankleY,
  );
  // Tepede kollar düz: omuzu el çevresinde, kalça ayağa erişecek açıya yerleştir.
  var best = hand + _polar(-110, reachTop);
  var bestErr = double.infinity;
  for (var a = -160.0; a <= -60.0; a += 0.5) {
    final sh = hand + _polar(a, reachTop);
    final hip = sh - _polar(torsoStart, _L.torso);
    final err = ((hip - ankle).distance - legs).abs();
    if (err < bestErr) {
      bestErr = err;
      best = sh;
    }
  }
  final hipStart = best - _polar(torsoStart, _L.torso);
  const foot = 100.0;
  final props = <_Prop>[
    if (elevated)
      _Prop.box(
        Offset(ankle.dx - 0.14, ankle.dy + math.sin(_rad(foot)) * _L.foot),
        Offset(ankle.dx + 0.10, _floorY),
      ),
  ];
  return _Spec(
    category: _Category.verticalPush,
    label: elevated ? 'Yükseltilmiş Pike' : 'Pike Şınav',
    keyJoint: _KeyJoint.elbow,
    props: props,
    start: _Pose(
      hip: hipStart,
      torso: torsoStart,
      hand: hand,
      elbow: const Offset(-0.6, -1),
      ankle: ankle,
      knee: const Offset(1, 0),
      foot: foot,
    ),
    end: _Pose(
      hip: hipEnd,
      torso: torsoEnd,
      hand: hand,
      elbow: const Offset(-0.6, -1),
      ankle: ankle,
      knee: const Offset(1, 0),
      foot: foot,
    ),
  );
}

/// Decline şınav: eller zeminde sabit, ayaklar arkadaki yükseltide. Dipte
/// gövde ayaklardan ellere [pitch] derece eğimle iner; omuz ve baş zeminin
/// üstünde kalır. Başlangıçta kollar gergin.
_Spec _declineSpec(double pitch, {String label = 'Decline Şınav'}) {
  const hand = Offset(0.88, 0.905);
  // Dipte omuz: el bileğinin ~0.12 önünde, zeminden ~0.115 yukarıda.
  const bottom = Offset(1.0, 0.79);
  final down = Offset(math.cos(_rad(pitch)), math.sin(_rad(pitch)));
  final ankle = bottom - down * _bodyLen;
  final top = _circleMeet(
    hand,
    _pushReachTop,
    ankle,
    _bodyLen,
    from: ankle,
    to: hand,
  );
  final foot = 100 + pitch;
  final toeY = ankle.dy + math.sin(_rad(foot)) * _L.foot;
  return _Spec(
    category: _Category.horizontalPush,
    label: label,
    keyJoint: _KeyJoint.elbow,
    props: [
      _Prop.box(
        Offset(ankle.dx - 0.14, math.max(ankle.dy + 0.03, toeY + 0.004)),
        Offset(ankle.dx + 0.10, _floorY),
      ),
    ],
    start: _plankPose(
      ankle,
      top,
      hand,
      elbow: const Offset(-1, -0.3),
      foot: foot,
    ),
    end: _plankPose(
      ankle,
      bottom,
      hand,
      elbow: const Offset(-1, -0.5),
      foot: foot,
      // Baş nötr, zemine çarpmadan ellerin önünde kalır.
      head: 0,
    ),
  );
}

/// Decline bench: sehpa baş tarafı aşağıda ~20° eğimli; dizler üst uçta
/// bükülür, ayak bilekleri silindir pedin altına kilitlenir. Bar alt göğüs
/// hizasına dikey iner.
_Spec _declineBenchSpec(String label) {
  const tilt = 20.0;
  const hip = Offset(0.50, 0.53);
  final dir = _polar(tilt, 1);
  final n = Offset(-dir.dy, dir.dx); // sehpaya doğru (aşağı) normal
  final shoulder = hip + dir * _L.torso;
  final a = hip - dir * 0.22 + n * 0.055;
  final b = shoulder + dir * 0.20 + n * 0.055;
  // Alt göğüs (gövdenin ~%70'i) üzerinde dikey bar hattı.
  final chestX = (hip + dir * (_L.torso * 0.70) - n * 0.05).dx;
  const ankle = Offset(0.262, 0.655);
  final pose = _Pose(
    hip: hip,
    torso: tilt,
    hand: Offset(chestX, 0.34),
    elbow: const Offset(-0.3, 1),
    ankle: ankle,
    knee: const Offset(-1, -1),
    foot: 165,
  );
  return _Spec(
    category: _Category.horizontalPush,
    label: label,
    keyJoint: _KeyJoint.elbow,
    facing: -1,
    load: _Load.barbell,
    props: [
      _Prop.bench(a, b),
      // Ayak sabitleme: silindir ped + direği.
      const _Prop.pad(Offset(0.204, 0.612), Offset(0.210, 0.612), w: 0.056),
      _Prop.pad(
        const Offset(0.207, 0.62),
        Offset(a.dx + 0.02, _floorY),
        w: 0.012,
      ),
    ],
    start: pose,
    end: _Pose(
      hip: hip,
      torso: tilt,
      hand: Offset(chestX, 0.49),
      elbow: const Offset(-0.3, 1),
      ankle: ankle,
      knee: const Offset(-1, -1),
      foot: 165,
    ),
  );
}

/// Incline dumbbell curl: ~45° eğimli sehpada sırt yaslı oturuş. Üst kol
/// omuzdan dikey aşağı (gövdenin hafif gerisinde) sabit sarkar; dirsek
/// menteşe olur, önkol düz kol (~174°) → dambıl omuz hizasında (~38°) döner.
_Spec _inclineCurlSpec(_Spec base) {
  const tilt = 45.0;
  const hip = Offset(0.52, 0.64);
  const torso = -90 - tilt;
  final shoulder = hip + _polar(torso, _L.torso);
  // Üst kol dikeyden 4° geride (sehpa yönünde) sarkar.
  final elbow = shoulder + _polar(94, _L.upperArm);
  final handStart = elbow + _polar(88, _L.forearm);
  final handEnd = elbow + _polar(-48, _L.forearm);
  final u = _polar(torso, 1);
  final back = -_perp(u);
  const ankle = Offset(0.84, 0.885);
  _Pose pose(Offset hand) => _Pose(
    hip: hip,
    torso: torso,
    head: -112,
    hand: hand,
    elbow: const Offset(-0.3, 1),
    ankle: ankle,
    knee: const Offset(1, -0.2),
    elbowPivot: elbow,
  );
  return base.copyWith(
    label: 'Incline Curl',
    props: [
      // Oturak ve ~45° sırt pedi (sırtın arkasında, başı da destekler).
      _Prop.bench(const Offset(0.40, 0.69), const Offset(0.64, 0.69)),
      _Prop.bench(
        hip + back * 0.072 - u * 0.02,
        shoulder + back * 0.072 + u * 0.10,
      ),
    ],
    start: pose(handStart),
    end: pose(handEnd),
  );
}

/// Bacakları kalçadan [flex] derece öne uzatır (L-sit / leg raise).
_Pose _hipFlexed(_Pose p, double flex, double facing) {
  final leg = p.torso + 180 - flex * facing;
  return p.withLeg(
    ankle: p.hip + _polar(leg, _legLen * 0.998),
    knee: const Offset(0, -1),
    foot: leg - 10 * facing,
  );
}

/// Hareketin kalıp pozlarına adından çıkarılan varyasyon kinematiğini
/// uygular (eğim, öne eğilme, ters-V ekseni, kalça açısı, hollow yayı).
_Spec _resolveSpec(Exercise exercise) {
  final v = _classify(exercise);
  final k = FormKinematics.of(exercise);
  final base = _specFor(v);
  switch (v) {
    case _Variant.pushUp:
    case _Variant.inclinePushUp:
    case _Variant.declinePushUp:
    case _Variant.pseudoPlanchePushUp:
      if (k.leanOffset <= 0 && k.bodyPitchDeg == 0) return base;
      if (k.leanOffset <= 0 && k.bodyPitchDeg < 0) {
        return _declineSpec(-k.bodyPitchDeg, label: base.label);
      }
      final flat = k.leanOffset > 0
          ? _floorPushSpec(
              category: base.category,
              label: base.label,
              lean: k.leanOffset,
              reachTop: 0.294,
            )
          : _specFor(_Variant.pushUp);
      return _pitchedSpec(flat, k.bodyPitchDeg, label: base.label);
    case _Variant.pikePushUp:
      final axis = k.bodyAxisDeg ?? FormKinematics.kPikeAxisDeg;
      return _pikeSpec(axis, elevated: k.platform == FormPlatform.feet);
    case _Variant.pullUp:
      if (k.asymmetry == FormAsymmetry.oneArm) {
        // Serbest kol bardan ayrılır, omzun altında gövde yanında sarkar.
        _Pose free(_Pose p) {
          final sh = p.hip + _polar(p.torso, _L.torso + p.lift);
          return p.withFarHand(
            sh + const Offset(-0.012, 0.296),
            elbow2: const Offset(-1, 0.2),
          );
        }

        return base.copyWith(
          label: 'Tek Kol Barfiks',
          start: free(base.start),
          end: free(base.end),
        );
      }
      final flex = k.hipFlexionDeg;
      if (flex == null) return base;
      return base.copyWith(
        label: 'L-Sit Barfiks',
        start: _hipFlexed(base.start, flex, base.facing),
        end: _hipFlexed(base.end, flex, base.facing),
      );
    case _Variant.deadHang:
      final key = _normalize('${exercise.id} ${exercise.name}');
      if (!key.contains('towel') && !key.contains('havlu')) return base;
      // Havlu: eller bardan aşağı sarkan havlu uçlarını kavrar; uçlar
      // yumruğun altından sarkar.
      const drop = Offset(0, 0.15);
      return base.copyWith(
        label: 'Havlu Asılı Kalma',
        props: [
          _Prop.bar(_bar),
          _Prop.towel(_bar, _bar + drop + const Offset(0, 0.085)),
        ],
        start: base.start.translated(drop),
        end: base.end.translated(drop),
      );
    case _Variant.benchPress:
      final key = _normalize('${exercise.id} ${exercise.name}');
      if (!key.contains('decline')) return base;
      return _declineBenchSpec(base.label);
    case _Variant.dumbbellCurl:
      final key = _normalize('${exercise.id} ${exercise.name}');
      if (!key.contains('incline') && !key.contains('egimli')) return base;
      return _inclineCurlSpec(base);
    case _Variant.hangingLegRaise:
    case _Variant.lSit:
      final flex = k.hipFlexionDeg;
      if (flex == null) return base;
      return base.copyWith(end: _hipFlexed(base.end, flex, base.facing));
    case _Variant.hollowHold:
      if (!k.hollowArc) return base;
      return base.copyWith(
        end: base.end.withLeg(
          ankle:
              base.end.hip +
              _polar(-FormKinematics.hollowLegLiftDeg, _legLen * 0.998),
        ),
      );
    default:
      return base;
  }
}

_Spec _specFor(_Variant v) {
  switch (v) {
    // ===================== DİKEY ÇEKİŞ =====================
    case _Variant.pullUp:
      return const _Spec(
        category: _Category.verticalPull,
        label: 'Barfiks',
        keyJoint: _KeyJoint.elbow,
        floor: false,
        props: [_Prop.bar(_bar)],
        start: _hangPose,
        end: _pullTopPose,
      );
    case _Variant.muscleUp:
      return const _Spec(
        category: _Category.verticalPull,
        label: 'Muscle-up',
        keyJoint: _KeyJoint.elbow,
        floor: false,
        props: [_Prop.bar(_bar)],
        start: _hangPose,
        end: _Pose(
          hip: Offset(0.665, 0.10),
          torso: -84,
          hand: _bar,
          elbow: Offset(-1, 0),
          ankle: Offset(0.64, 0.545),
          foot: 70,
        ),
      );
    case _Variant.latPulldown:
      return const _Spec(
        category: _Category.verticalPull,
        label: 'Lat Pulldown',
        keyJoint: _KeyJoint.elbow,
        props: [_Prop.bench(Offset(0.40, 0.66), Offset(0.66, 0.66))],
        load: _Load.handle,
        cable: Offset(0.64, -0.22),
        start: _Pose(
          hip: Offset(0.55, 0.62),
          torso: -96,
          hand: Offset(0.60, 0.015),
          elbow: Offset(0.3, 1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(1, -1),
        ),
        end: _Pose(
          hip: Offset(0.55, 0.62),
          torso: -102,
          head: -85,
          hand: Offset(0.60, 0.30),
          elbow: Offset(-0.2, 1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(1, -1),
        ),
      );
    case _Variant.uprightRow:
      return _Spec(
        category: _Category.verticalPull,
        label: 'Upright Row',
        keyJoint: _KeyJoint.elbow,
        load: _Load.dumbbell,
        start: _stand(hand: const Offset(0.63, 0.46)),
        end: _stand(
          hand: const Offset(0.66, 0.15),
          elbow: const Offset(-0.2, -1),
        ),
      );
    case _Variant.shrug:
      return _Spec(
        category: _Category.verticalPull,
        label: 'Shrug',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.dumbbell,
        start: _stand(hand: _handHang, handRel: true),
        end: _stand(hand: _handHang, handRel: true, lift: 0.04),
      );

    // ===================== YATAY ÇEKİŞ =====================
    case _Variant.bentRow:
      return const _Spec(
        category: _Category.horizontalPull,
        label: 'Row',
        keyJoint: _KeyJoint.elbow,
        load: _Load.barbell,
        start: _Pose(
          hip: Offset(0.48, 0.50),
          torso: -22,
          hand: Offset(0.77, 0.69),
          elbow: Offset(-0.3, -1),
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.3),
        ),
        end: _Pose(
          hip: Offset(0.48, 0.50),
          torso: -25,
          hand: Offset(0.64, 0.60),
          elbow: Offset(-0.5, -1),
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.3),
        ),
      );
    case _Variant.dbRow:
      return const _Spec(
        category: _Category.horizontalPull,
        label: 'Tek Kol Row',
        keyJoint: _KeyJoint.elbow,
        load: _Load.dumbbell,
        props: [_Prop.bench(Offset(0.30, 0.64), Offset(1.00, 0.64))],
        start: _Pose(
          hip: Offset(0.50, 0.50),
          torso: -10,
          hand: Offset(0.80, 0.76),
          elbow: Offset(-0.3, -1),
          hand2: Offset(0.95, 0.62),
          elbow2: Offset(-0.3, -1),
          ankle: Offset(0.42, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.30, 0.60),
          knee2: Offset(0.4, 1),
          foot2: 180,
        ),
        end: _Pose(
          hip: Offset(0.50, 0.50),
          torso: -12,
          hand: Offset(0.66, 0.56),
          elbow: Offset(-0.4, -1),
          hand2: Offset(0.95, 0.62),
          elbow2: Offset(-0.3, -1),
          ankle: Offset(0.42, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.30, 0.60),
          knee2: Offset(0.4, 1),
          foot2: 180,
        ),
      );
    case _Variant.seatedRow:
      return const _Spec(
        category: _Category.horizontalPull,
        label: 'Cable Row',
        keyJoint: _KeyJoint.elbow,
        load: _Load.handle,
        cable: Offset(1.10, 0.52),
        props: [
          _Prop.bench(Offset(0.25, 0.69), Offset(0.62, 0.69)),
          _Prop.pad(Offset(0.95, 0.56), Offset(0.95, 0.74), w: 0.025),
        ],
        start: _Pose(
          hip: Offset(0.45, 0.66),
          torso: -70,
          hand: Offset(0.86, 0.46),
          elbow: Offset(-0.3, 1),
          ankle: Offset(0.88, 0.66),
          knee: Offset(0, -1),
          foot: -80,
        ),
        end: _Pose(
          hip: Offset(0.45, 0.66),
          torso: -95,
          hand: Offset(0.56, 0.50),
          elbow: Offset(-1, -0.1),
          ankle: Offset(0.88, 0.66),
          knee: Offset(0, -1),
          foot: -80,
        ),
      );
    case _Variant.facePull:
      return _Spec(
        category: _Category.horizontalPull,
        label: 'Face Pull',
        keyJoint: _KeyJoint.elbow,
        load: _Load.handle,
        cable: const Offset(1.15, 0.05),
        start: _stand(hand: const Offset(0.30, -0.02), handRel: true),
        end: _stand(
          hand: const Offset(0.06, -0.10),
          handRel: true,
          elbow: const Offset(-0.6, -1),
        ),
      );
    case _Variant.rearFly:
      return const _Spec(
        category: _Category.horizontalPull,
        label: 'Rear Delt Fly',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.dumbbell,
        // Kalçadan ~45° öne eğik, sırt düz, dizler hafif bükülü. Kollar
        // (yan ve ön görünümde) 3B açış yayından çözülür.
        start: _Pose(
          hip: Offset(0.44, 0.48),
          torso: -45,
          head: -30,
          hand: Offset(0.02, 0.29),
          handRel: true,
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.3),
        ),
        end: _Pose(
          hip: Offset(0.44, 0.48),
          torso: -45,
          head: -30,
          hand: Offset(0.02, 0.29),
          handRel: true,
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.3),
        ),
      );
    case _Variant.australianRow:
      return const _Spec(
        category: _Category.horizontalPull,
        label: 'Australian Row',
        keyJoint: _KeyJoint.elbow,
        facing: -1,
        props: [_Prop.bar(Offset(0.92, 0.40))],
        start: _Pose(
          hip: Offset(0.637, 0.776),
          torso: -13,
          hand: Offset(0.92, 0.40),
          elbow: Offset(-0.5, 1),
          ankle: Offset(0.20, 0.88),
          knee: Offset(0, -1),
          foot: -70,
        ),
        end: _Pose(
          hip: Offset(0.582, 0.642),
          torso: -32,
          hand: Offset(0.92, 0.40),
          elbow: Offset(-0.5, 1),
          ankle: Offset(0.20, 0.88),
          knee: Offset(0, -1),
          foot: -70,
        ),
      );

    // ===================== DİKEY İTİŞ =====================
    case _Variant.overheadPress:
    case _Variant.dbShoulderPress:
      return _Spec(
        category: _Category.verticalPush,
        label: 'Omuz Pres',
        keyJoint: _KeyJoint.elbow,
        load: v == _Variant.overheadPress ? _Load.barbell : _Load.dumbbell,
        start: _stand(
          hand: const Offset(0.67, 0.135),
          elbow: const Offset(0.2, 1),
        ),
        end: _stand(hand: const Offset(0.62, -0.145)),
      );
    case _Variant.lateralRaise:
      return _Spec(
        category: _Category.verticalPush,
        label: 'Lateral Raise',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.dumbbell,
        start: _stand(hand: const Offset(0.63, 0.46)),
        end: _stand(hand: const Offset(0.90, 0.15)),
      );
    case _Variant.pikePushUp:
      return _pikeSpec(FormKinematics.kPikeAxisDeg, elevated: false);
    case _Variant.handstandPushUp:
      return const _Spec(
        category: _Category.verticalPush,
        label: 'Amuda Kalkış Şınavı',
        keyJoint: _KeyJoint.elbow,
        facing: -1,
        props: [_Prop.wall(Offset(0.47, -0.3), Offset(0.47, _floorY))],
        start: _Pose(
          hip: Offset(0.60, 0.45),
          torso: 90,
          hand: Offset(0.62, 0.905),
          elbow: Offset(1, 0),
          ankle: Offset(0.56, 0.01),
          foot: -90,
        ),
        end: _Pose(
          hip: Offset(0.60, 0.295),
          torso: 90,
          hand: Offset(0.62, 0.905),
          elbow: Offset(1, 0),
          ankle: Offset(0.56, -0.145),
          foot: -90,
        ),
      );

    // ===================== YATAY İTİŞ =====================
    case _Variant.pushUp:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Şınav',
        keyJoint: _KeyJoint.elbow,
        start: _pushTopPose,
        end: _pushBottomPose,
      );
    case _Variant.inclinePushUp:
      // Standart şınav ayak bileği çevresinde +22° (baş yukarı) döner; eller
      // yükseltiye çıkar.
      return _pitchedSpec(
        _specFor(_Variant.pushUp),
        FormKinematics.kPitchDeg,
        label: 'Eğimli Şınav',
      );
    case _Variant.kneePushUp:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Diz Şınavı',
        keyJoint: _KeyJoint.elbow,
        start: _Pose(
          hip: Offset(0.588, 0.768),
          torso: -35,
          hand: Offset(0.85, 0.905),
          elbow: Offset(-1, -0.3),
          ankle: Offset(0.22, 0.77),
          knee: Offset(0.2, 1),
          foot: 180,
        ),
        end: _Pose(
          hip: Offset(0.627, 0.86),
          torso: -10,
          hand: Offset(0.85, 0.905),
          elbow: Offset(-1, -0.4),
          ankle: Offset(0.22, 0.77),
          knee: Offset(0.2, 1),
          foot: 180,
        ),
      );
    case _Variant.declinePushUp:
      // Standart şınav eller çevresinde −22° (ayaklar yukarı) döner; ayaklar
      // yükseltiye çıkar.
      return _declineSpec(FormKinematics.kDeclinePitchDeg);
    case _Variant.pseudoPlanchePushUp:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Pseudo Planche',
        keyJoint: _KeyJoint.elbow,
        // Eller kalça hizasına doğru geride, omuzlar bileklerin belirgin
        // önünde (öne eğilme); ayak parmakları üzerinde.
        start: _Pose(
          hip: Offset(0.633, 0.74),
          torso: -15.5,
          hand: Offset(0.76, 0.905),
          elbow: Offset(-1, -0.2),
          ankle: Offset(0.20, 0.86),
          knee: Offset(0, -1),
          foot: 70,
        ),
        end: _Pose(
          hip: Offset(0.649, 0.824),
          torso: -4.6,
          hand: Offset(0.76, 0.905),
          elbow: Offset(-1, -0.2),
          ankle: Offset(0.20, 0.86),
          knee: Offset(0, -1),
          foot: 70,
        ),
      );
    case _Variant.plancheLean:
      return _floorPushSpec(
        category: _Category.isometric,
        label: 'Planche Lean',
        lean: FormKinematics.kPlancheLean,
        reachTop: _L.upperArm + _L.forearm - 0.004,
        hold: true,
      );
    case _Variant.benchPress:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Bench Press',
        keyJoint: _KeyJoint.elbow,
        facing: -1,
        load: _Load.barbell,
        props: [_Prop.bench(Offset(0.30, 0.655), Offset(0.98, 0.655))],
        start: _Pose(
          hip: Offset(0.55, 0.60),
          torso: 0,
          hand: Offset(0.84, 0.30),
          elbow: Offset(-0.3, 1),
          ankle: Offset(0.36, 0.895),
          knee: Offset(-1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.55, 0.60),
          torso: 0,
          hand: Offset(0.82, 0.47),
          elbow: Offset(-0.3, 1),
          ankle: Offset(0.36, 0.895),
          knee: Offset(-1, -0.2),
        ),
      );
    case _Variant.inclineBenchPress:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Incline Press',
        keyJoint: _KeyJoint.elbow,
        facing: -1,
        load: _Load.dumbbell,
        props: [
          _Prop.bench(Offset(0.44, 0.73), Offset(0.84, 0.50)),
          _Prop.bench(Offset(0.28, 0.73), Offset(0.48, 0.73)),
        ],
        start: _Pose(
          hip: Offset(0.50, 0.65),
          torso: -30,
          hand: Offset(0.76, 0.19),
          elbow: Offset(-0.3, 1),
          ankle: Offset(0.32, 0.895),
          knee: Offset(-1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.50, 0.65),
          torso: -30,
          hand: Offset(0.73, 0.36),
          elbow: Offset(-0.4, 1),
          ankle: Offset(0.32, 0.895),
          knee: Offset(-1, -0.2),
        ),
      );
    case _Variant.machineChestPress:
      return const _Spec(
        category: _Category.horizontalPush,
        label: 'Chest Press',
        keyJoint: _KeyJoint.elbow,
        load: _Load.handle,
        props: [
          _Prop.bench(Offset(0.40, 0.66), Offset(0.66, 0.66)),
          _Prop.pad(Offset(0.42, 0.62), Offset(0.40, 0.28)),
        ],
        start: _Pose(
          hip: Offset(0.50, 0.62),
          torso: -92,
          hand: Offset(0.06, 0.06),
          handRel: true,
          elbow: Offset(-1, 0.3),
          ankle: Offset(0.76, 0.90),
          knee: Offset(1, -1),
        ),
        end: _Pose(
          hip: Offset(0.50, 0.62),
          torso: -92,
          hand: Offset(0.30, 0.04),
          handRel: true,
          elbow: Offset(-0.2, 1),
          ankle: Offset(0.76, 0.90),
          knee: Offset(1, -1),
        ),
      );
    case _Variant.flyHighToLow:
      return _Spec(
        category: _Category.horizontalPush,
        label: 'Fly',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.handle,
        cable: const Offset(0.30, -0.18),
        start: _stand(
          hand: const Offset(0.12, 0.02),
          handRel: true,
          elbow: const Offset(0.2, 1),
        ),
        end: _stand(
          hand: const Offset(0.27, 0.10),
          handRel: true,
          elbow: const Offset(0.2, 1),
        ),
      );
    case _Variant.flyMid:
      return _Spec(
        category: _Category.horizontalPush,
        label: 'Fly',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.handle,
        cable: const Offset(0.20, 0.16),
        start: _stand(
          hand: const Offset(0.10, 0.03),
          handRel: true,
          elbow: const Offset(0.2, 1),
        ),
        end: _stand(
          hand: const Offset(0.28, 0.07),
          handRel: true,
          elbow: const Offset(0.2, 1),
        ),
      );
    case _Variant.flyLowToHigh:
      return _Spec(
        category: _Category.horizontalPush,
        label: 'Fly',
        keyJoint: _KeyJoint.shoulder,
        load: _Load.handle,
        cable: const Offset(0.30, 0.88),
        start: _stand(
          hand: const Offset(0.06, 0.22),
          handRel: true,
          elbow: const Offset(0.3, 1),
        ),
        end: _stand(
          hand: const Offset(0.26, 0.055),
          handRel: true,
          elbow: const Offset(0.2, 1),
        ),
      );

    // ===================== DIPS =====================
    case _Variant.dip:
      return const _Spec(
        category: _Category.dips,
        label: 'Dips',
        keyJoint: _KeyJoint.elbow,
        floor: false,
        props: [_Prop.parallelBars(Offset(0.70, 0.50), 0.14, Offset(0, 0.95))],
        start: _Pose(
          hip: Offset(0.674, 0.489),
          torso: -85,
          hand: Offset(0.70, 0.50),
          elbow: Offset(-1, 0),
          ankle: Offset(0.55, 0.82),
          knee: Offset(1, 0.3),
          foot: 60,
        ),
        end: _Pose(
          hip: Offset(0.623, 0.618),
          torso: -68,
          hand: Offset(0.70, 0.50),
          elbow: Offset(-1, 0),
          ankle: Offset(0.46, 0.86),
          knee: Offset(1, 0.3),
          foot: 60,
        ),
      );

    // ===================== ÇÖMELME =====================
    case _Variant.squat:
      return const _Spec(
        category: _Category.squat,
        label: 'Squat',
        keyJoint: _KeyJoint.knee,
        start: _Pose(
          hip: Offset(0.58, 0.46),
          torso: -88,
          hand: Offset(0.30, 0.02),
          handRel: true,
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.44, 0.70),
          torso: -55,
          hand: Offset(0.30, 0.02),
          handRel: true,
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
      );
    case _Variant.backSquat:
      return const _Spec(
        category: _Category.squat,
        label: 'Back Squat',
        keyJoint: _KeyJoint.knee,
        load: _Load.barbellBack,
        start: _Pose(
          hip: Offset(0.58, 0.46),
          torso: -86,
          hand: Offset(-0.07, 0.0),
          handRel: true,
          elbow: Offset(-0.3, 1),
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.44, 0.70),
          torso: -52,
          hand: Offset(-0.05, 0.05),
          handRel: true,
          elbow: Offset(-0.3, 1),
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
      );
    case _Variant.frontSquat:
      return const _Spec(
        category: _Category.squat,
        label: 'Front Squat',
        keyJoint: _KeyJoint.knee,
        load: _Load.barbellFront,
        start: _Pose(
          hip: Offset(0.58, 0.46),
          torso: -90,
          hand: Offset(0.07, -0.01),
          handRel: true,
          elbow: Offset(1, 0.2),
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.46, 0.71),
          torso: -66,
          hand: Offset(0.07, -0.01),
          handRel: true,
          elbow: Offset(1, 0.2),
          ankle: _ankleStand,
          knee: Offset(1, -0.2),
        ),
      );
    case _Variant.boxJump:
      return const _Spec(
        category: _Category.squat,
        label: 'Kutu Sıçrama',
        keyJoint: _KeyJoint.knee,
        props: [_Prop.box(Offset(0.68, 0.715), Offset(0.98, _floorY))],
        start: _Pose(
          hip: Offset(0.28, 0.70),
          torso: -50,
          hand: Offset(-0.15, 0.26),
          handRel: true,
          ankle: Offset(0.40, 0.90),
          knee: Offset(1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.80, 0.265),
          torso: -88,
          hand: Offset(0.22, 0.12),
          handRel: true,
          ankle: Offset(0.80, 0.70),
          knee: Offset(1, -0.2),
        ),
      );
    case _Variant.lunge:
      return const _Spec(
        category: _Category.squat,
        label: 'Hamle',
        keyJoint: _KeyJoint.knee,
        start: _Pose(
          hip: Offset(0.58, 0.47),
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.76, 0.90),
          knee: Offset(1, 0),
          ankle2: Offset(0.38, 0.86),
          knee2: Offset(0.2, 1),
          foot2: 60,
        ),
        end: _Pose(
          hip: Offset(0.57, 0.66),
          torso: -88,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.76, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.38, 0.86),
          knee2: Offset(0.2, 1),
          foot2: 60,
        ),
      );
    case _Variant.bulgarianSplitSquat:
      return const _Spec(
        category: _Category.squat,
        label: 'Bulgarian Split Squat',
        keyJoint: _KeyJoint.knee,
        props: [_Prop.bench(Offset(0.08, 0.655), Offset(0.36, 0.655))],
        start: _Pose(
          hip: Offset(0.60, 0.47),
          torso: -88,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.72, 0.90),
          knee: Offset(1, 0),
          ankle2: Offset(0.30, 0.61),
          knee2: Offset(0, 1),
          foot2: 175,
        ),
        end: _Pose(
          hip: Offset(0.58, 0.66),
          torso: -80,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.72, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.30, 0.61),
          knee2: Offset(0, 1),
          foot2: 175,
        ),
      );
    case _Variant.pistolSquat:
      return const _Spec(
        category: _Category.squat,
        label: 'Pistol Squat',
        keyJoint: _KeyJoint.knee,
        start: _Pose(
          hip: Offset(0.55, 0.46),
          torso: -88,
          hand: Offset(0.30, 0.02),
          handRel: true,
          ankle: Offset(0.55, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.82, 0.80),
          knee2: Offset(1, 0),
        ),
        end: _Pose(
          hip: Offset(0.42, 0.74),
          torso: -50,
          hand: Offset(0.30, 0.02),
          handRel: true,
          ankle: Offset(0.55, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.86, 0.71),
          knee2: Offset(0, -1),
        ),
      );
    case _Variant.shrimpSquat:
      // Tek bacak çömelme: destek ayağı yerde sabit; arka bacak dizden
      // geriye katlanır, ayağı arkada havada aynı taraf eliyle kavranır.
      // Dipte destek dizi öne bükülür, kalça iner, arka diz yere yaklaşır
      // (zemine değmez).
      return const _Spec(
        category: _Category.squat,
        label: 'Shrimp Squat',
        keyJoint: _KeyJoint.knee,
        start: _Pose(
          hip: Offset(0.57, 0.47),
          torso: -84,
          hand: Offset(0.88, 0.20),
          hand2: Offset(0.43, 0.45),
          elbow2: Offset(-0.3, 1),
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.44, 0.50),
          knee2: Offset(0, 1),
          foot2: -120,
        ),
        end: _Pose(
          hip: Offset(0.44, 0.66),
          torso: -75,
          hand: Offset(0.80, 0.36),
          hand2: Offset(0.297, 0.612),
          elbow2: Offset(-0.3, 1),
          ankle: Offset(0.58, 0.90),
          knee: Offset(1, -0.2),
          ankle2: Offset(0.317, 0.641),
          knee2: Offset(0, 1),
          foot2: -125,
        ),
      );
    case _Variant.legPress:
      return const _Spec(
        category: _Category.squat,
        label: 'Leg Press',
        keyJoint: _KeyJoint.knee,
        load: _Load.footPlate,
        props: [_Prop.bench(Offset(0.10, 0.50), Offset(0.44, 0.79))],
        start: _Pose(
          hip: Offset(0.40, 0.70),
          torso: -140,
          hand: Offset(0.45, 0.74),
          elbow: Offset(0, 1),
          ankle: Offset(0.62, 0.45),
          knee: Offset(-0.5, -1),
          foot: -120,
        ),
        end: _Pose(
          hip: Offset(0.40, 0.70),
          torso: -140,
          hand: Offset(0.45, 0.74),
          elbow: Offset(0, 1),
          ankle: Offset(0.70, 0.37),
          knee: Offset(-0.5, -1),
          foot: -120,
        ),
      );
    case _Variant.legExtension:
      // Leg extension makinesi: sırt destekli koltuk, diz hizasında makine
      // pivotu ve kaval kemiği alt ucunda silindir ayak pedi. Uyluk ve gövde
      // sabit; alt bacak diz menteşesi etrafında ~90° → ~174° açılır.
      return const _Spec(
        category: _Category.squat,
        label: 'Leg Extension',
        keyJoint: _KeyJoint.knee,
        load: _Load.rollerFront,
        props: [
          // Koltuk + sırt pedi
          _Prop.bench(Offset(0.35, 0.668), Offset(0.69, 0.668)),
          _Prop.pad(Offset(0.392, 0.63), Offset(0.366, 0.33), w: 0.034),
          // Pivot kolonu (diz hizasına kadar)
          _Prop.pad(Offset(0.712, 0.69), Offset(0.712, _floorY), w: 0.014),
        ],
        start: _Pose(
          hip: _legExtHip,
          torso: -95,
          hand: Offset(0.55, 0.655),
          elbow: Offset(-1, 0),
          ankle: Offset(0.71, 0.84),
          knee: Offset(1, -0.2),
          foot: -4,
          kneePivot: _legExtKnee,
        ),
        end: _Pose(
          hip: _legExtHip,
          torso: -95,
          hand: Offset(0.55, 0.655),
          elbow: Offset(-1, 0),
          // Diz + polar(6°, baldır): ~174° (tam uzanmaya yakın, aşırı
          // gerilme yok).
          ankle: Offset(0.92879, 0.64300),
          knee: Offset(1, -0.2),
          foot: -86,
          kneePivot: _legExtKnee,
        ),
      );
    case _Variant.calfRaise:
      return const _Spec(
        category: _Category.squat,
        label: 'Kalf',
        keyJoint: _KeyJoint.ankle,
        start: _Pose(
          hip: _hipStand,
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: _ankleStand,
        ),
        end: _Pose(
          hip: Offset(0.61, 0.40),
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.62, 0.845),
          foot: 52,
        ),
      );
    case _Variant.seatedCalfRaise:
      return const _Spec(
        category: _Category.squat,
        label: 'Oturarak Kalf',
        keyJoint: _KeyJoint.ankle,
        load: _Load.plateKnee,
        props: [_Prop.bench(Offset(0.28, 0.71), Offset(0.58, 0.71))],
        start: _Pose(
          hip: Offset(0.46, 0.67),
          torso: -88,
          hand: Offset(0.64, 0.64),
          elbow: Offset(0, 1),
          ankle: Offset(0.69, 0.90),
          knee: Offset(0.3, -1),
        ),
        end: _Pose(
          hip: Offset(0.46, 0.67),
          torso: -88,
          hand: Offset(0.64, 0.60),
          elbow: Offset(0, 1),
          ankle: Offset(0.70, 0.845),
          knee: Offset(0.3, -1),
          foot: 52,
        ),
      );

    // ===================== KALÇA MENTEŞESİ =====================
    case _Variant.deadlift:
      return const _Spec(
        category: _Category.hinge,
        label: 'Deadlift',
        keyJoint: _KeyJoint.hip,
        load: _Load.barbell,
        start: _Pose(
          hip: Offset(0.40, 0.60),
          torso: -15,
          hand: _handHang,
          handRel: true,
          ankle: _ankleStand,
          knee: Offset(1, -0.3),
        ),
        end: _Pose(
          hip: Offset(0.57, 0.46),
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: _ankleStand,
          knee: Offset(1, -0.3),
        ),
      );
    case _Variant.romanianDeadlift:
      return const _Spec(
        category: _Category.hinge,
        label: 'RDL',
        keyJoint: _KeyJoint.hip,
        load: _Load.barbell,
        start: _Pose(
          hip: Offset(0.40, 0.50),
          torso: -12,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.57, 0.90),
          knee: Offset(1, -0.3),
        ),
        end: _Pose(
          hip: Offset(0.57, 0.46),
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.57, 0.90),
          knee: Offset(1, -0.3),
        ),
      );
    case _Variant.backExtension:
      return const _Spec(
        category: _Category.hinge,
        label: 'Back Extension',
        keyJoint: _KeyJoint.hip,
        props: [
          _Prop.pad(Offset(0.45, 0.63), Offset(0.58, 0.53), w: 0.035),
          _Prop.pad(Offset(0.13, 0.86), Offset(0.13, _floorY), w: 0.03),
        ],
        start: _Pose(
          hip: Offset(0.50, 0.55),
          // Dipte baş zemine değmeden pedin önünde sarkar.
          torso: 50,
          hand: Offset(0.06, 0.06),
          handRel: true,
          elbow: Offset(1, 0),
          ankle: Offset(0.18, 0.82),
          knee: Offset(0, -1),
          foot: 100,
        ),
        end: _Pose(
          hip: Offset(0.50, 0.55),
          torso: -40,
          hand: Offset(0.06, 0.06),
          handRel: true,
          elbow: Offset(1, 0),
          ankle: Offset(0.18, 0.82),
          knee: Offset(0, -1),
          foot: 100,
        ),
      );
    case _Variant.hipThrust:
      return const _Spec(
        category: _Category.hinge,
        label: 'Hip Thrust',
        keyJoint: _KeyJoint.hip,
        load: _Load.barbellHip,
        props: [_Prop.bench(Offset(0.02, 0.675), Offset(0.30, 0.675))],
        start: _Pose(
          hip: Offset(0.52, 0.86),
          torso: -140,
          head: 180,
          hand: Offset(0.52, 0.78),
          elbow: Offset(0, -1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
        end: _Pose(
          hip: Offset(0.56, 0.64),
          torso: 180,
          head: 180,
          hand: Offset(0.56, 0.57),
          elbow: Offset(0, -1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
      );
    case _Variant.gluteBridge:
      return const _Spec(
        category: _Category.hinge,
        label: 'Köprü',
        keyJoint: _KeyJoint.hip,
        start: _Pose(
          hip: Offset(0.60, 0.86),
          torso: 180,
          head: 180,
          hand: Offset(0.62, 0.90),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
        end: _Pose(
          hip: Offset(0.546, 0.688),
          torso: 145,
          head: 180,
          hand: Offset(0.62, 0.90),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
      );
    case _Variant.legCurl:
      // Yüzüstü (prone) leg curl: kalça ve uyluk sehpada sabit, diz sehpa
      // ucunda makine pivotunda. Alt bacak diz menteşesi etrafında düzden
      // (~178°) ~90° yukarı bükülür; aşil hizasındaki silindir ped bacağı
      // izler, ayak bileği nötr / hafif dorsifleksiyonda kalır.
      return const _Spec(
        category: _Category.hinge,
        label: 'Leg Curl',
        keyJoint: _KeyJoint.knee,
        load: _Load.rollerBack,
        props: [
          _Prop.bench(Offset(0.285, 0.855), Offset(0.95, 0.855)),
          // Pivot kolonu (diz hizası)
          _Prop.pad(Offset(0.27, 0.86), Offset(0.27, _floorY), w: 0.014),
        ],
        start: _Pose(
          hip: _legCurlHip,
          torso: 0,
          hand: Offset(0.95, 0.835),
          elbow: Offset(-0.3, 1),
          // Diz + polar(182°, baldır): dize göre hafif bükülü düz bacak.
          ankle: Offset(0.05013, 0.79232),
          knee: Offset(0, -1),
          foot: 88,
          kneePivot: _legCurlKnee,
        ),
        end: _Pose(
          hip: _legCurlHip,
          torso: 0,
          hand: Offset(0.95, 0.835),
          elbow: Offset(-0.3, 1),
          ankle: Offset(0.27, 0.58),
          knee: Offset(0, -1),
          foot: 182,
          kneePivot: _legCurlKnee,
        ),
      );
    case _Variant.nordicCurl:
      return const _Spec(
        category: _Category.hinge,
        label: 'Nordic Curl',
        keyJoint: _KeyJoint.knee,
        props: [_Prop.pad(Offset(0.15, 0.83), Offset(0.27, 0.83), w: 0.03)],
        start: _Pose(
          hip: Offset(0.46, 0.64),
          torso: -90,
          hand: Offset(0.08, 0.10),
          handRel: true,
          ankle: Offset(0.22, 0.88),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
        end: _Pose(
          hip: Offset(0.676, 0.80),
          torso: -20,
          hand: Offset(0.18, 0.22),
          handRel: true,
          ankle: Offset(0.22, 0.88),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
      );

    // ===================== KOL İZOLASYON =====================
    case _Variant.curl:
    case _Variant.dumbbellCurl:
      return _Spec(
        category: _Category.armIsolation,
        label: 'Biceps Curl',
        keyJoint: _KeyJoint.elbow,
        load: v == _Variant.curl ? _Load.barbell : _Load.dumbbell,
        start: _stand(
          hand: const Offset(0.62, 0.47),
          elbow: const Offset(-0.3, 1),
        ),
        end: _stand(
          hand: const Offset(0.68, 0.20),
          elbow: const Offset(-0.3, 1),
        ),
      );
    case _Variant.wristCurl:
      // Oturarak bilek curl: önkollar uyluk üstünde sabit, eller dizlerin
      // hemen önünden taşar. Üst kol ve dirsek iki fazda da aynı; hareket
      // yalnızca bilekte (sarkık ekstansiyon → yukarı fleksiyon).
      const seated = _Pose(
        hip: Offset(0.42, 0.67),
        torso: -36,
        head: -62,
        hand: Offset(0.72, 0.632),
        elbow: Offset(-1, 0.4),
        ankle: Offset(0.69, 0.90),
        knee: Offset(0.3, -1),
        wrist: 62,
      );
      return const _Spec(
        category: _Category.armIsolation,
        label: 'Bilek Curl',
        keyJoint: _KeyJoint.wrist,
        load: _Load.dumbbell,
        props: [_Prop.bench(Offset(0.20, 0.71), Offset(0.50, 0.71))],
        start: seated,
        end: _Pose(
          hip: Offset(0.42, 0.67),
          torso: -36,
          head: -62,
          hand: Offset(0.72, 0.632),
          elbow: Offset(-1, 0.4),
          ankle: Offset(0.69, 0.90),
          knee: Offset(0.3, -1),
          wrist: -58,
        ),
      );
    case _Variant.pushdown:
      return _Spec(
        category: _Category.armIsolation,
        label: 'Pushdown',
        keyJoint: _KeyJoint.elbow,
        load: _Load.handle,
        cable: const Offset(0.78, -0.22),
        start: _stand(
          hand: const Offset(0.70, 0.24),
          elbow: const Offset(-0.1, 1),
        ),
        end: _stand(hand: const Offset(0.64, 0.47)),
      );
    case _Variant.skullCrusher:
      return const _Spec(
        category: _Category.armIsolation,
        label: 'Skull Crusher',
        keyJoint: _KeyJoint.elbow,
        facing: -1,
        load: _Load.dumbbell,
        props: [_Prop.bench(Offset(0.30, 0.655), Offset(0.98, 0.655))],
        start: _Pose(
          hip: Offset(0.55, 0.60),
          torso: 0,
          hand: Offset(0.95, 0.50),
          elbow: Offset(-0.4, -1),
          ankle: Offset(0.36, 0.895),
          knee: Offset(-1, -0.2),
        ),
        end: _Pose(
          hip: Offset(0.55, 0.60),
          torso: 0,
          hand: Offset(0.82, 0.295),
          elbow: Offset(-0.4, -1),
          ankle: Offset(0.36, 0.895),
          knee: Offset(-1, -0.2),
        ),
      );
    case _Variant.overheadExtension:
      return _Spec(
        category: _Category.armIsolation,
        label: 'Triceps Extension',
        keyJoint: _KeyJoint.elbow,
        load: _Load.dumbbell,
        start: _stand(
          hand: const Offset(-0.06, -0.10),
          handRel: true,
          elbow: const Offset(0.3, -1),
        ),
        end: _stand(
          hand: const Offset(0.03, -0.305),
          handRel: true,
          elbow: const Offset(0.3, -1),
        ),
      );

    // ===================== DİNAMİK KARIN =====================
    case _Variant.crunch:
      return const _Spec(
        category: _Category.dynamicCore,
        label: 'Crunch',
        keyJoint: _KeyJoint.hip,
        start: _Pose(
          hip: Offset(0.55, 0.86),
          torso: 180,
          hand: Offset(-0.10, -0.06),
          handRel: true,
          elbow: Offset(0.3, -1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
        end: _Pose(
          hip: Offset(0.55, 0.86),
          torso: -150,
          hand: Offset(-0.06, -0.10),
          handRel: true,
          elbow: Offset(0.3, -1),
          ankle: Offset(0.80, 0.90),
          knee: Offset(0, -1),
        ),
      );
    case _Variant.cableCrunch:
      return const _Spec(
        category: _Category.dynamicCore,
        label: 'Cable Crunch',
        keyJoint: _KeyJoint.hip,
        load: _Load.handle,
        cable: Offset(0.70, -0.15),
        start: _Pose(
          hip: Offset(0.46, 0.65),
          torso: -88,
          hand: Offset(0.06, -0.03),
          handRel: true,
          elbow: Offset(1, 0.3),
          ankle: Offset(0.20, 0.88),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
        end: _Pose(
          hip: Offset(0.42, 0.62),
          torso: -15,
          head: 30,
          hand: Offset(0.07, 0.03),
          handRel: true,
          elbow: Offset(0.3, 1),
          ankle: Offset(0.20, 0.88),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
      );
    case _Variant.hangingLegRaise:
      return const _Spec(
        category: _Category.dynamicCore,
        label: 'Bacak Kaldırma',
        keyJoint: _KeyJoint.hip,
        floor: false,
        props: [_Prop.bar(_bar)],
        start: _Pose(
          hip: Offset(0.70, 0.71),
          torso: -90,
          hand: _bar,
          ankle: Offset(0.70, 1.155),
          foot: 70,
        ),
        end: _Pose(
          hip: Offset(0.68, 0.70),
          torso: -92,
          hand: _bar,
          ankle: Offset(1.12, 0.66),
          knee: Offset(0, -1),
          foot: -10,
        ),
      );
    case _Variant.abWheel:
      return const _Spec(
        category: _Category.dynamicCore,
        label: 'Ab Wheel',
        keyJoint: _KeyJoint.hip,
        load: _Load.wheel,
        start: _Pose(
          hip: Offset(0.522, 0.80),
          torso: -10,
          hand: Offset(1.10, 0.86),
          elbow: Offset(0, 1),
          ankle: Offset(0.12, 0.86),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
        end: _Pose(
          hip: Offset(0.45, 0.58),
          torso: -5,
          head: 40,
          hand: Offset(0.78, 0.86),
          elbow: Offset(0, 1),
          ankle: Offset(0.12, 0.86),
          knee: Offset(0.3, 1),
          foot: 180,
        ),
      );
    case _Variant.pallofPress:
      return _Spec(
        category: _Category.dynamicCore,
        label: 'Pallof Press',
        keyJoint: _KeyJoint.elbow,
        load: _Load.handle,
        // Kablo sporcunun yanından, göğüs (el) hizasında yatay gelir: yan
        // görünümde makara gövde hizasında (uzak tarafta), ön görünümde
        // yalnızca bir yanda (bkz. [_FrontView._oneSidedCable]).
        cable: const Offset(0.60, 0.25),
        start: _stand(
          hand: const Offset(0.07, 0.09),
          handRel: true,
          elbow: const Offset(-0.2, 1),
        ),
        end: _stand(hand: const Offset(0.295, 0.09), handRel: true),
      );

    // ===================== İZOMETRİK =====================
    case _Variant.plank:
      return const _Spec(
        category: _Category.isometric,
        label: 'Plank',
        keyJoint: _KeyJoint.hip,
        start: _Pose(
          hip: Offset(0.665, 0.83),
          torso: -10,
          hand: Offset(1.10, 0.905),
          ankle: Offset(0.22, 0.86),
          knee: Offset(0, -1),
          foot: 100,
        ),
        end: _Pose(
          hip: Offset(0.66, 0.775),
          torso: -4,
          hand: Offset(1.10, 0.905),
          ankle: Offset(0.22, 0.86),
          knee: Offset(0, -1),
          foot: 100,
        ),
      );
    case _Variant.sidePlank:
      return const _Spec(
        category: _Category.isometric,
        label: 'Yan Plank',
        keyJoint: _KeyJoint.hip,
        // Yan duruş (göğüs kameraya dönük): alt dirsek omzun dikey hizasında,
        // önkol zeminde; gövde ve bacaklar düz diyagonal, ayaklar üst üste,
        // üst kol yukarı uzanmış. Zemine bakan alt kenar = oblikler.
        start: _Pose(
          hip: Offset(0.60, 0.86),
          torso: -9,
          hand: Offset(1.03, 0.905),
          elbow: Offset(-0.3, 1),
          hand2: Offset(0.93, 0.62),
          elbow2: Offset(1, 0.3),
          ankle: Offset(0.145, 0.87),
          knee: Offset(0, -1),
          foot: 30,
        ),
        end: _Pose(
          hip: Offset(0.588, 0.789),
          torso: -10.4,
          hand: Offset(1.03, 0.905),
          elbow: Offset(-0.3, 1),
          hand2: Offset(0.875, 0.42),
          elbow2: Offset(1, 0),
          ankle: Offset(0.145, 0.87),
          knee: Offset(0, -1),
          foot: 30,
        ),
      );
    case _Variant.hollowHold:
      return const _Spec(
        category: _Category.isometric,
        label: 'Hollow',
        keyJoint: _KeyJoint.hip,
        start: _Pose(
          hip: Offset(0.52, 0.87),
          torso: 180,
          hand: Offset(-0.30, -0.02),
          handRel: true,
          ankle: Offset(0.86, 0.56),
          knee: Offset(0, -1),
        ),
        end: _Pose(
          hip: Offset(0.52, 0.87),
          torso: -167,
          hand: Offset(-0.30, -0.06),
          handRel: true,
          ankle: Offset(0.96, 0.75),
          knee: Offset(0, -1),
        ),
      );
    case _Variant.archHold:
      return const _Spec(
        category: _Category.isometric,
        label: 'Arch',
        keyJoint: _KeyJoint.hip,
        start: _Pose(
          hip: Offset(0.48, 0.865),
          torso: 0,
          hand: Offset(0.30, 0.03),
          handRel: true,
          ankle: Offset(0.03, 0.88),
          knee: Offset(0, 1),
          foot: 180,
        ),
        end: _Pose(
          hip: Offset(0.48, 0.87),
          torso: -14,
          hand: Offset(0.30, -0.05),
          handRel: true,
          ankle: Offset(0.04, 0.79),
          knee: Offset(0, 1),
          foot: 170,
        ),
      );
    case _Variant.lSit:
      return const _Spec(
        category: _Category.isometric,
        label: 'L-Sit',
        keyJoint: _KeyJoint.hip,
        props: [
          _Prop.parallelBars(Offset(0.60, 0.48), 0.09, Offset(0, _floorY)),
        ],
        start: _Pose(
          hip: Offset(0.60, 0.47),
          torso: -90,
          hand: Offset(0.60, 0.48),
          ankle: Offset(0.60, 0.86),
          knee: Offset(1, 0),
          foot: 70,
        ),
        end: _Pose(
          hip: Offset(0.60, 0.47),
          torso: -90,
          hand: Offset(0.60, 0.48),
          ankle: Offset(1.04, 0.48),
          knee: Offset(0, -1),
          foot: 0,
        ),
      );
    case _Variant.supportHold:
      return const _Spec(
        category: _Category.isometric,
        label: 'Destek Tutuşu',
        keyJoint: _KeyJoint.elbow,
        floor: false,
        props: [_Prop.parallelBars(Offset(0.70, 0.50), 0.14, Offset(0, 0.95))],
        start: _Pose(
          hip: Offset(0.68, 0.52),
          torso: -88,
          hand: Offset(0.70, 0.50),
          elbow: Offset(-1, 0),
          ankle: Offset(0.66, 0.96),
          foot: 70,
        ),
        end: _Pose(
          hip: Offset(0.684, 0.489),
          torso: -87,
          hand: Offset(0.70, 0.50),
          elbow: Offset(-1, 0),
          ankle: Offset(0.55, 0.82),
          knee: Offset(1, 0.3),
          foot: 60,
        ),
      );
    case _Variant.tuckPlanche:
      return const _Spec(
        category: _Category.isometric,
        label: 'Tuck Planche',
        keyJoint: _KeyJoint.elbow,
        start: _Pose(
          hip: Offset(0.38, 0.74),
          torso: -20,
          hand: Offset(0.62, 0.905),
          elbow: Offset(-1, -0.3),
          ankle: Offset(0.42, 0.90),
          knee: Offset(1, -0.3),
          foot: 10,
        ),
        end: _Pose(
          hip: Offset(0.40, 0.62),
          torso: -4,
          hand: Offset(0.62, 0.905),
          elbow: Offset(-1, -0.3),
          ankle: Offset(0.40, 0.80),
          knee: Offset(1, 0.3),
          foot: 60,
        ),
      );
    case _Variant.tuckFrontLever:
    case _Variant.frontLeverRaise:
      final tuck = v == _Variant.tuckFrontLever;
      return _Spec(
        // Tuck front lever statik tutuş; front lever raise asılıdan lever'a
        // dinamik bir dikey çekiş (lat) hareketidir.
        category: tuck ? _Category.isometric : _Category.verticalPull,
        label: tuck ? 'Tuck Front Lever' : 'Front Lever Raise',
        keyJoint: _KeyJoint.shoulder,
        facing: -1,
        floor: false,
        props: const [_Prop.bar(_bar)],
        start: _hangPose,
        end: _Pose(
          hip: const Offset(0.30, 0.39),
          torso: 0,
          hand: _bar,
          ankle: tuck ? const Offset(0.40, 0.56) : const Offset(-0.15, 0.40),
          knee: tuck ? const Offset(1, -0.6) : const Offset(0, -1),
          foot: tuck ? 20 : 180,
        ),
      );
    case _Variant.deadHang:
      return const _Spec(
        category: _Category.isometric,
        label: 'Asılı Kalma',
        keyJoint: _KeyJoint.shoulder,
        floor: false,
        props: [_Prop.bar(_bar)],
        start: _Pose(
          hip: Offset(0.70, 0.735),
          torso: -90,
          hand: _bar,
          ankle: Offset(0.69, 1.18),
          foot: 70,
          lift: 0.025,
        ),
        end: _Pose(
          hip: Offset(0.70, 0.71),
          torso: -90,
          hand: _bar,
          ankle: Offset(0.69, 1.155),
          foot: 70,
        ),
      );
    case _Variant.pullUpHold:
      return const _Spec(
        category: _Category.isometric,
        label: 'Barfiks Tutuş',
        keyJoint: _KeyJoint.elbow,
        floor: false,
        props: [_Prop.bar(_bar)],
        start: _hangPose,
        end: _pullTopPose,
      );
    case _Variant.wallSit:
      return const _Spec(
        category: _Category.isometric,
        label: 'Duvar Oturuşu',
        keyJoint: _KeyJoint.knee,
        props: [_Prop.wall(Offset(0.29, -0.3), Offset(0.29, _floorY))],
        start: _Pose(
          hip: Offset(0.36, 0.48),
          torso: -90,
          hand: _handHang,
          handRel: true,
          ankle: Offset(0.54, 0.90),
          knee: Offset(1, -1),
        ),
        end: _Pose(
          hip: Offset(0.36, 0.68),
          torso: -90,
          hand: Offset(0.16, 0.26),
          handRel: true,
          ankle: Offset(0.59, 0.90),
          knee: Offset(1, -1),
        ),
      );
  }
}

// ---------------------------------------------------------------------------
// Çizim
// ---------------------------------------------------------------------------

class _FigureColors {
  const _FigureColors({
    required this.muscle,
    required this.skin,
    required this.gap,
    required this.prop,
    required this.load,
    required this.floor,
    required this.highlight,
    required this.labelStyle,
  });

  final Color muscle;
  final Color skin;
  final Color gap;
  final Color prop;
  final Color load;
  final Color floor;
  final Color highlight;
  final TextStyle labelStyle;

  @override
  bool operator ==(Object other) =>
      other is _FigureColors &&
      other.muscle == muscle &&
      other.skin == skin &&
      other.gap == gap &&
      other.prop == prop &&
      other.load == load &&
      other.floor == floor &&
      other.highlight == highlight &&
      other.labelStyle == labelStyle;

  @override
  int get hashCode =>
      Object.hash(muscle, skin, gap, prop, load, floor, highlight, labelStyle);
}

/// Catmull-Rom ile kapalı, yumuşak yol.
Path _smoothClosed(List<Offset> p) {
  final path = Path()..moveTo(p[0].dx, p[0].dy);
  final n = p.length;
  for (var i = 0; i < n; i++) {
    final p0 = p[(i - 1 + n) % n];
    final p1 = p[i];
    final p2 = p[(i + 1) % n];
    final p3 = p[(i + 2) % n];
    final c1 = p1 + (p2 - p0) / 6;
    final c2 = p2 - (p3 - p1) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path..close();
}

/// Kas karnı şeklinde (ortası şişkin) uzuv yolu.
Path _limbPath(
  Offset a,
  Offset b,
  double wa,
  double wm,
  double wb, {
  double bias = 0,
}) {
  final d = b - a;
  final u = _unit(d);
  final n = _perp(u);
  final mid = a + d * 0.42;
  return _smoothClosed([
    a - u * (wa * 0.85),
    a + n * wa,
    mid + n * (wm * (1 + bias)),
    b + n * wb,
    b + u * (wb * 0.85),
    b - n * wb,
    mid - n * (wm * (1 - bias)),
    a - n * wa,
  ]);
}

/// Back squat barı: üst trapez / arka omuz hattında, boynun arkasında.
Offset _backBarCenter(_Skeleton s, double facing) =>
    s.shoulder - _perp(s.torsoDir) * (facing * 0.07) - s.torsoDir * 0.01;

/// Silindir pedin merkezi: ayak bileğinin hemen üstünde, baldırın arka
/// ([_Load.rollerBack], aşil) ya da ön ([_Load.rollerFront], kaval) yüzünde.
Offset _rollerCenter(_Leg leg, double facing, _Load load) {
  final shin = _unit(leg.ankle - leg.knee);
  final back = _rotVec(shin, 90 * facing);
  final side = load == _Load.rollerBack ? back : -back;
  return leg.ankle - shin * 0.03 + side * 0.047;
}

class _FormPainter extends CustomPainter {
  _FormPainter({
    required this.animation,
    required this.spec,
    required this.intensity,
    required this.colors,
    required this.front,
    required this.grip,
    required this.topInset,
    required this.handMode,
    required this.variant,
    this.mirror = false,
    this.walk = false,
    this.live = false,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final _Spec spec;
  final Map<_Part, double> intensity;
  final _FigureColors colors;

  /// Ön perspektif (true) ya da yan perspektif.
  final bool front;
  final _Grip grip;

  /// Üstteki gösterge / açı düğmesi için ayrılan boşluk (px).
  final double topInset;

  /// Elin hareketteki görevi (zemin / bar / kavrama / serbest).
  final _HandMode handMode;

  /// Ön görünümde dirsek kutup vektörü seçimi için hareket varyantı.
  final _Variant variant;

  /// Alternatif tekrarın ikinci tarafı (Archer: sol kol çeker; Lunge: diğer
  /// bacak önde).
  final bool mirror;

  /// Yürüyen hamle: her adımda arka bacak öne savrulur ve zemin geriye
  /// kayar (ileri yürüyüş akışı).
  final bool walk;

  /// Animasyon oynuyor (yürüyüş akışı yalnızca oynarken; sabitlenen
  /// fazlarda standart Başlangıç / Bitiş pozları gösterilir).
  final bool live;

  /// Yürüyen hamlede şu an kalkış + adım (geri dönüş) yarısında mı.
  bool get _rising =>
      walk && live && animation.status == AnimationStatus.reverse;

  /// Faz pozu; alternatif hamlede bacaklar yer değiştirir.
  /// Yan görünüm iskeleti. Rear delt fly'da kollar ön görünümle aynı 3B
  /// açış yayından çözülür ve yan düzleme (z, y) izdüşürülür: kollar
  /// sarkık başlangıçtan omuz hizasında yanlara açılır (yukarı-geri değil).
  _Skeleton _sideSkeleton(double t, {bool? rising}) {
    final s = _Skeleton.from(_poseAt(t, rising: rising), spec.facing);
    final projected =
        (variant == _Variant.rearFly && grip.fly != null) ||
        variant == _Variant.backSquat;
    if (!projected) return s;
    final rig = _FrontRig.from(s, grip, t, variant);
    Offset side(_V3 v) => Offset(v.z, v.y);
    final (sh, el, wr) = rig.arms3[0];
    final near = _Arm(side(sh), side(el), side(wr));
    final far = _Arm(
      near.shoulder + _depth,
      near.elbow + _depth,
      near.wrist + _depth,
    );
    return s.withArms(near, far);
  }

  _Pose _poseAt(double t, {bool? rising}) {
    _Pose side(_Pose p) =>
        mirror && variant == _Variant.lunge ? p.swappedLegs() : p;
    if (rising ?? _rising) {
      return _walkStep(side(spec.end), side(spec.start), t);
    }
    return side(_Pose.lerp(spec.start, spec.end, t));
  }

  /// Yürüyen hamlede kalkış + adım: dipten ([bottom]) kalkarken arka bacak
  /// öne savrulup yeni ön bacak olur; öndeki (basan) ayak gövde ilerledikçe
  /// kameraya göre geriye kayar (zemin de aynı hızla kayar). Sonda poz,
  /// diğer bacağın önde olduğu Başlangıç'tır ([top] bacakları yer
  /// değiştirmiş). [t]: geri dönüşte 1 → 0.
  _Pose _walkStep(_Pose bottom, _Pose top, double t) {
    final r = 1 - t;
    final p = _Pose.lerp(bottom, top.swappedLegs(), r);
    final bump = math.sin(math.pi * r);
    final a2 = p.ankle2;
    if (a2 == null) return p;
    // Savrulan ayak (öne ilerleyen) yerden kalkar; kalça adım ortasında
    // hafifçe yükselir (basan bacak düzleşir).
    final swingNear = top.swappedLegs().ankle.dx > bottom.ankle.dx;
    final lift = Offset(0, -0.09 * bump);
    return _Pose(
      hip: p.hip + Offset(0, -0.06 * bump),
      torso: p.torso,
      head: p.head,
      hand: p.hand,
      handRel: p.handRel,
      elbow: p.elbow,
      hand2: p.hand2,
      elbow2: p.elbow2,
      ankle: swingNear ? p.ankle + lift : p.ankle,
      knee: p.knee,
      foot: p.foot,
      ankle2: swingNear ? a2 : a2 + lift,
      knee2: p.knee2,
      foot2: p.foot2,
      lift: p.lift,
    );
  }

  /// Yürüyüş ilerlemesi (adım sayısı, 0–2): zemin işaretlerinin kayması.
  double get _walkProgress {
    final base = mirror ? 1.0 : 0.0;
    return _rising ? base + (1 - animation.value) : base;
  }

  /// Şu an önde olan bacak sporcunun sağı mı.
  bool get _rightLeads {
    final swapped = _rising && animation.value < 0.5;
    return mirror == swapped;
  }

  static const double _pad = 0.05;
  static const double _plate = 0.085;
  static const double _bell = 0.032;
  static const double _roller = 0.026;

  /// Yürüyen hamlede adım boyu (basan ayağın kameraya göre geriye kayması
  /// = ön ve arka ayak bileği arası) ve zemin işaret aralığı (iki adım bu
  /// aralığın tam katı: döngü sarmasında kesintisiz).
  static const double _walkStride = 0.38;
  static const double _walkTick = 0.19;

  /// Animasyon boyunca figürün kapladığı alan (sabit çerçeve için).
  Rect _bounds() {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    void add(Offset o) {
      minX = math.min(minX, o.dx);
      minY = math.min(minY, o.dy);
      maxX = math.max(maxX, o.dx);
      maxY = math.max(maxY, o.dy);
    }

    for (final rising in [false, if (walk) true]) {
      for (var i = 0; i <= 6; i++) {
        final ti = spec.isometric ? 1.0 : i / 6;
        final s = _sideSkeleton(ti, rising: rising);
        s.points.forEach(add);
        final load = _loadCenter(s);
        if (load != null) {
          final r = _loadRadius;
          add(load + Offset(r, r));
          add(load - Offset(r, r));
        }
      }
    }
    for (final p in spec.props) {
      switch (p.kind) {
        case _PropKind.bar:
          add(p.a + const Offset(0.04, 0.04));
          add(p.a - const Offset(0.04, 0.12));
          break;
        case _PropKind.parallelBars:
          add(p.a - Offset(p.w, 0));
          add(p.a + Offset(p.w, 0));
          break;
        case _PropKind.bench:
        case _PropKind.box:
        case _PropKind.pad:
        case _PropKind.towel:
          add(p.a);
          add(p.b);
          break;
        case _PropKind.wall:
          add(Offset(p.a.dx, minY));
          break;
      }
    }
    final cable = spec.cable;
    if (cable != null) add(cable);
    if (spec.floor) add(Offset(minX, _floorY));
    return Rect.fromLTRB(minX, minY, maxX, maxY).inflate(_pad);
  }

  double get _loadRadius => switch (spec.load) {
    _Load.barbell ||
    _Load.barbellBack ||
    _Load.barbellFront ||
    _Load.barbellHip ||
    _Load.plateKnee => _plate,
    _Load.wheel => 0.045,
    _Load.dumbbell => _bell,
    _Load.rollerBack || _Load.rollerFront => _roller,
    _Load.handle || _Load.footPlate => 0.02,
    _Load.none => 0,
  };

  Offset _front(_Skeleton s) => _perp(s.torsoDir) * spec.facing;

  Offset? _loadCenter(_Skeleton s) {
    switch (spec.load) {
      case _Load.none:
      case _Load.footPlate:
        return null;
      case _Load.dumbbell:
      case _Load.barbell:
      case _Load.handle:
        // Bilek curl'de yük avuçta, elin doğrultusunda bilekle birlikte döner.
        if (s.wrist != 0) return s.arm.wrist + s.handDir(s.arm) * 0.045;
        return s.arm.wrist + _unit(s.arm.wrist - s.arm.elbow) * 0.012;
      case _Load.barbellBack:
        return _backBarCenter(s, spec.facing);
      case _Load.barbellFront:
        return s.shoulder + _front(s) * 0.085;
      case _Load.barbellHip:
        return s.hip + _front(s) * 0.10;
      case _Load.plateKnee:
        return s.leg.knee + const Offset(-0.06, -0.08);
      case _Load.wheel:
        return Offset(s.arm.wrist.dx, _floorY - 0.045);
      case _Load.rollerBack:
      case _Load.rollerFront:
        return _rollerCenter(s.leg, spec.facing, spec.load);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (variant == _Variant.sidePlank) {
      _paintSidePlank(canvas, size);
      return;
    }
    final bounds = front ? _frontBounds() : _bounds();
    final availH = math.max(1.0, size.height - topInset);
    // Küçük kalıplar (ör. tuck planche) aşırı büyütülmesin: en fazla
    // 0.8 birim yükseklik tüm alanı doldurur.
    final scale = math.min(
      math.min(size.width / bounds.width, availH / bounds.height),
      availH / 0.8,
    );
    final dx = (size.width - bounds.width * scale) / 2 - bounds.left * scale;
    final dy =
        topInset + (availH - bounds.height * scale) / 2 - bounds.top * scale;

    final t = animation.value;
    // İzometrik tutuş: figür 2. pozisyonda sabit; animasyon yalnızca
    // gerilim nabzını sürer.
    final poseT = spec.isometric ? 1.0 : t;
    final s = front
        ? _Skeleton.from(_poseAt(poseT), spec.facing)
        : _sideSkeleton(poseT);

    // Zemin (tam genişlik).
    if (spec.floor) {
      final y = _floorY * scale + dy;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = colors.floor
          ..strokeWidth = 1,
      );
    }

    // Yürüyen hamle: zemin işaretleri adım boyunca geriye kayar.
    if (walk && spec.floor && !front) {
      final y = _floorY * scale + dy;
      final shift = (_walkProgress * _walkStride) % _walkTick;
      final tick = Paint()
        ..color = colors.floor
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final x0 = -dx / scale;
      final x1 = (size.width - dx) / scale;
      for (
        var x = (x0 / _walkTick).floor() * _walkTick - shift;
        x <= x1 + _walkTick;
        x += _walkTick
      ) {
        final sx = x * scale + dx;
        canvas.drawLine(Offset(sx, y + 3), Offset(sx - 6, y + 9), tick);
      }
    }
    if (walk) {
      final painter = TextPainter(
        text: TextSpan(
          text: _rightLeads ? 'Sağ bacak önde' : 'Sol bacak önde',
          style: colors.labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          size.width - painter.width - 4,
          size.height - painter.height - 2,
        ),
      );
      painter.dispose();
    }

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    final px = 1 / scale; // 1 ekran pikseli (figür biriminde)

    if (front) {
      _paintFrontScene(canvas, s, px, poseT, t);
      canvas.restore();
      return;
    }

    _paintProps(canvas, px);
    _paintCable(canvas, s, px);
    _paintBody(canvas, s, px, t);
    _paintLoad(canvas, s, px);
    _paintJointArc(canvas, s, px);
    canvas.restore();

    if (spec.isometric) _paintAngleLabel(canvas, s, scale, Offset(dx, dy));
  }

  // ---------------------------------------------------------------- props
  void _paintProps(Canvas canvas, double px) {
    Paint line(double w) => Paint()
      ..color = colors.prop
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * px
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = colors.prop;
    for (final p in spec.props) {
      switch (p.kind) {
        case _PropKind.bar:
          // Yan görünümde bar kesiti (el halkası bunu sarar); üstte taşıyıcı.
          canvas.drawLine(p.a, p.a - const Offset(0, 0.14), line(1.5));
          canvas.drawCircle(p.a, 0.016, Paint()..color = colors.load);
          break;
        case _PropKind.parallelBars:
          final y = p.a.dy + 0.016;
          canvas.drawLine(
            Offset(p.a.dx - p.w, y),
            Offset(p.a.dx + p.w, y),
            line(5),
          );
          for (final x in [p.a.dx - p.w * 0.7, p.a.dx + p.w * 0.7]) {
            canvas.drawLine(Offset(x, y), Offset(x, p.b.dy), line(2.5));
          }
          break;
        case _PropKind.bench:
          final u = _unit(p.b - p.a);
          final n = _perp(u);
          final down = n.dy >= 0 ? n : -n;
          final pad = Path()
            ..moveTo(p.a.dx, p.a.dy)
            ..lineTo(p.b.dx, p.b.dy)
            ..lineTo((p.b + down * p.w).dx, (p.b + down * p.w).dy)
            ..lineTo((p.a + down * p.w).dx, (p.a + down * p.w).dy)
            ..close();
          canvas.drawPath(pad, fill);
          for (final f in [0.15, 0.85]) {
            final top = Offset.lerp(p.a, p.b, f)! + down * p.w;
            if (top.dy < _floorY) {
              canvas.drawLine(top, Offset(top.dx, _floorY), line(2.5));
            }
          }
          break;
        case _PropKind.box:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromPoints(p.a, p.b),
              const Radius.circular(0.012),
            ),
            line(2),
          );
          break;
        case _PropKind.wall:
          canvas.drawLine(p.a, p.b, line(3));
          break;
        case _PropKind.towel:
          _paintTowel(canvas, p.a, p.b, p.w, px);
          break;
        case _PropKind.pad:
          canvas.drawLine(
            p.a,
            p.b,
            Paint()
              ..color = colors.prop
              ..strokeWidth = p.w
              ..strokeCap = StrokeCap.round,
          );
          break;
      }
    }
  }

  void _paintCable(Canvas canvas, _Skeleton s, double px) {
    final anchor = spec.cable;
    if (anchor == null) return;
    canvas.drawLine(
      anchor,
      s.arm.wrist,
      Paint()
        ..color = colors.prop
        ..strokeWidth = 1.2 * px,
    );
    canvas.drawCircle(anchor, 0.018, Paint()..color = colors.prop);
    canvas.drawCircle(anchor, 0.007, Paint()..color = colors.gap);
  }

  // ---------------------------------------------------------------- body
  Color _fillFor(_Part part, double pulse) {
    final t = intensity[part] ?? 0;
    if (t <= 0) return colors.muscle;
    if (t < 0.6) {
      return Color.alphaBlend(
        colors.highlight.withValues(alpha: 0.28 + t * 0.6),
        colors.muscle,
      );
    }
    // Yüksek yük: tam ton; izometrikte gerilim nabzı.
    return Color.alphaBlend(
      colors.highlight.withValues(alpha: 0.7 + 0.3 * pulse),
      colors.muscle,
    );
  }

  void _paintBody(Canvas canvas, _Skeleton s, double px, double t) {
    final pulse = spec.isometric ? 0.5 + 0.5 * math.sin(t * math.pi) : 1.0;
    final glowFactor = spec.isometric ? 0.45 + 0.55 * pulse : 1.0;
    final gap = Paint()
      ..color = colors.gap
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * px
      ..strokeJoin = StrokeJoin.round;
    final edge = Paint()
      ..color = Color.lerp(colors.highlight, Colors.black, 0.28)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * px;
    final glow = Paint()
      ..maskFilter = ui.MaskFilter.blur(BlurStyle.normal, 6 * px);

    void part(Path path, _Part? p, {bool far = false, bool skin = false}) {
      final ti = p == null ? 0.0 : (intensity[p] ?? 0);
      var color = skin
          ? colors.skin
          : (p == null ? colors.muscle : _fillFor(p, pulse));
      if (ti >= 0.6 && !far) {
        glow.color = colors.highlight.withValues(alpha: 0.35 * ti * glowFactor);
        canvas.drawPath(path, glow);
      }
      if (far) color = Color.lerp(color, colors.gap, 0.35)!;
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(path, gap);
      if (ti >= 0.6 && !far) canvas.drawPath(path, edge);
    }

    void paintLeg(_Leg l, {required bool far}) {
      final foot = _unit(l.toe - l.ankle);
      part(
        _limbPath(l.ankle - foot * 0.022, l.toe, 0.022, 0.02, 0.014),
        null,
        far: far,
        skin: true,
      );
      final shin = _unit(l.ankle - l.knee);
      part(
        _limbPath(
          l.knee - shin * 0.01,
          l.ankle,
          0.035,
          0.043,
          0.021,
          bias: 0.25 * spec.facing,
        ),
        _Part.calf,
        far: far,
      );
      final thigh = _unit(l.knee - l.hip);
      part(
        _limbPath(l.hip - thigh * 0.02, l.knee, 0.062, 0.06, 0.037),
        _Part.thigh,
        far: far,
      );
    }

    void paintArm(_Arm a, {required bool far}) {
      final fore = _unit(a.wrist - a.elbow);
      final upper = _unit(a.elbow - a.shoulder);
      part(
        _limbPath(a.elbow - fore * 0.01, a.wrist, 0.027, 0.031, 0.018),
        _Part.forearm,
        far: far,
      );
      _drawAnatomicalHand(
        canvas,
        wrist: a.wrist,
        fore: s.handDir(a),
        frontView: false,
        side: 1,
        far: far,
        px: px,
        mode: far && grip.asym == FormAsymmetry.oneArm ? _HandMode.free : null,
      );
      part(
        _limbPath(a.shoulder + upper * 0.03, a.elbow, 0.033, 0.04, 0.025),
        _Part.upperArm,
        far: far,
      );
      part(
        _limbPath(
          a.shoulder - upper * 0.025,
          a.shoulder + upper * 0.075,
          0.04,
          0.046,
          0.028,
        ),
        _Part.delt,
        far: far,
      );
    }

    // Uzak uzuvlar (arkada)
    paintLeg(s.farLeg, far: true);
    paintArm(s.farArm, far: true);

    // Gövde bloğu
    final u = s.torsoDir;
    final fr = _front(s);
    Offset tp(double sx, double o) => s.hip + u * (sx * _L.torso) + fr * o;
    final torso = _smoothClosed([
      tp(-0.06, 0.03),
      tp(0.05, 0.052),
      tp(0.35, 0.050),
      tp(0.55, 0.048),
      tp(0.75, 0.064),
      tp(0.92, 0.062),
      tp(1.04, 0.036),
      tp(1.07, -0.03),
      tp(0.95, -0.062),
      tp(0.75, -0.060),
      tp(0.50, -0.048),
      tp(0.30, -0.050),
      tp(0.08, -0.062),
      tp(-0.05, -0.042),
    ]);
    // Gövde içi kas bölgeleri (gövdeye kırpılır).
    final regions = <(_Part, List<Offset>)>[
      (
        _Part.pec,
        [tp(0.60, 0.006), tp(0.98, 0.006), tp(0.98, 0.09), tp(0.66, 0.09)],
      ),
      (
        _Part.abs,
        [tp(0.04, 0.006), tp(0.54, 0.006), tp(0.54, 0.09), tp(0.04, 0.09)],
      ),
      (
        _Part.lats,
        [tp(0.38, -0.006), tp(0.82, -0.006), tp(0.82, -0.09), tp(0.38, -0.09)],
      ),
      (
        _Part.traps,
        [tp(0.82, -0.006), tp(1.12, -0.006), tp(1.12, -0.09), tp(0.82, -0.09)],
      ),
      (
        _Part.lowerBack,
        [
          tp(-0.12, -0.006),
          tp(0.38, -0.006),
          tp(0.38, -0.09),
          tp(-0.12, -0.09),
        ],
      ),
      if ((intensity[_Part.oblique] ?? 0) > 0)
        (
          _Part.oblique,
          [
            tp(0.10, -0.012),
            tp(0.64, -0.012),
            tp(0.60, 0.095),
            tp(0.14, 0.095),
          ],
        ),
    ];
    // Işıltı (kırpılmadan, gövdenin dışına taşar).
    for (final r in regions) {
      final ti = intensity[r.$1] ?? 0;
      if (ti < 0.6) continue;
      final path = Path()..addPolygon(r.$2, true);
      glow.color = colors.highlight.withValues(alpha: 0.35 * ti * glowFactor);
      canvas.drawPath(Path.combine(PathOperation.intersect, path, torso), glow);
    }
    canvas.drawPath(torso, Paint()..color = colors.muscle);
    canvas.save();
    canvas.clipPath(torso);
    for (final r in regions) {
      final path = Path()..addPolygon(r.$2, true);
      canvas.drawPath(path, Paint()..color = _fillFor(r.$1, pulse));
      canvas.drawPath(path, gap);
      if ((intensity[r.$1] ?? 0) >= 0.6) canvas.drawPath(path, edge);
    }
    canvas.restore();
    canvas.drawPath(torso, gap);

    // Kalça (gluteus)
    part(
      _limbPath(tp(0.16, -0.035), tp(-0.10, -0.03), 0.032, 0.05, 0.034),
      _Part.glute,
    );

    // Yakın bacak
    paintLeg(s.leg, far: false);

    // Boyun ve baş
    final hd = s.headDir;
    part(
      _limbPath(
        s.shoulder - hd * 0.01,
        s.shoulder + hd * (_L.neck + 0.02),
        0.027,
        0.025,
        0.024,
      ),
      null,
      skin: true,
    );
    part(
      _limbPath(
        s.headCenter - hd * _L.head,
        s.headCenter + hd * (_L.head * 1.05),
        0.034,
        0.05,
        0.038,
        bias: 0.15 * spec.facing,
      ),
      null,
      skin: true,
    );

    // Yakın kol (en önde)
    paintArm(s.arm, far: false);
  }

  // ---------------------------------------------------------------- loads
  void _paintLoad(Canvas canvas, _Skeleton s, double px) {
    final fill = Paint()..color = colors.load;
    final hub = Paint()..color = colors.gap;
    if (spec.load == _Load.footPlate) {
      final dir = _unit(s.leg.toe - s.leg.ankle);
      final back = _unit(s.leg.knee - s.leg.ankle);
      final plate = s.leg.ankle + dir * 0.03 - back * 0.03;
      canvas.drawLine(
        plate - dir * 0.10,
        plate + dir * 0.10,
        Paint()
          ..color = colors.load
          ..strokeWidth = 0.022
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    final c = _loadCenter(s);
    if (c == null) return;
    switch (spec.load) {
      case _Load.barbell:
      case _Load.barbellBack:
      case _Load.barbellFront:
      case _Load.barbellHip:
      case _Load.plateKnee:
        canvas.drawCircle(c, _plate, fill);
        canvas.drawCircle(
          c,
          _plate * 0.72,
          Paint()
            ..color = colors.gap.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 * px,
        );
        canvas.drawCircle(c, 0.014, hub);
        break;
      case _Load.dumbbell:
        if (_hammerGrip) {
          // Çekiç tutuş: sap önkola dik, yan düzlemde tam boyuyla görünür.
          final fore = _unit(s.arm.wrist - s.arm.elbow);
          _paintDumbbellAxis(canvas, c, _perp(fore), fore, 0.05, px);
          break;
        }
        canvas.drawCircle(c, _bell, fill);
        canvas.drawCircle(c, 0.009, hub);
        break;
      case _Load.wheel:
        canvas.drawCircle(c, 0.045, fill);
        canvas.drawCircle(c, 0.016, hub);
        break;
      case _Load.handle:
        canvas.drawCircle(c, 0.012, fill);
        break;
      case _Load.rollerBack:
      case _Load.rollerFront:
        // Makine kolu diz pivotundan pede uzanır (bacağın dış yanında);
        // pivot göbeği diz eklemiyle çakışır.
        final pivot = s.leg.knee;
        canvas.drawLine(
          pivot,
          c,
          Paint()
            ..color = colors.load
            ..strokeWidth = 2.4 * px
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(pivot, 0.017, fill);
        canvas.drawCircle(pivot, 0.006, hub);
        canvas.drawCircle(c, _roller, fill);
        canvas.drawCircle(
          c,
          _roller * 0.62,
          Paint()
            ..color = colors.gap.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 * px,
        );
        canvas.drawCircle(c, 0.007, hub);
        break;
      case _Load.none:
      case _Load.footPlate:
        break;
    }
  }

  // ---------------------------------------------------------------- joint
  (Offset, Offset, Offset) _jointTriple(_Skeleton s) {
    // Alternatif hamlede yay her zaman öndeki (çalışan) bacakta.
    final leg = mirror && variant == _Variant.lunge ? s.farLeg : s.leg;
    return switch (spec.keyJoint) {
      _KeyJoint.elbow => (s.arm.elbow, s.arm.shoulder, s.arm.wrist),
      _KeyJoint.shoulder => (s.shoulder, s.hip, s.arm.elbow),
      _KeyJoint.hip => (s.hip, s.shoulder, leg.knee),
      _KeyJoint.knee => (leg.knee, s.hip, leg.ankle),
      _KeyJoint.ankle => (leg.ankle, leg.knee, leg.toe),
      _KeyJoint.wrist => (
        s.arm.wrist,
        s.arm.elbow,
        s.arm.wrist + s.handDir(s.arm) * 0.07,
      ),
    };
  }

  void _paintJointArc(Canvas canvas, _Skeleton s, double px) {
    final (joint, a, b) = _jointTriple(s);
    _drawArc(canvas, joint, a, b, px);
  }

  void _drawArc(Canvas canvas, Offset joint, Offset a, Offset b, double px) {
    final va = a - joint;
    final vb = b - joint;
    if (va.distance < 1e-6 || vb.distance < 1e-6) return;
    final angA = math.atan2(va.dy, va.dx);
    var sweep = math.atan2(vb.dy, vb.dx) - angA;
    while (sweep > math.pi) {
      sweep -= 2 * math.pi;
    }
    while (sweep < -math.pi) {
      sweep += 2 * math.pi;
    }
    final rect = Rect.fromCircle(center: joint, radius: 0.085);
    canvas.drawArc(
      rect,
      angA,
      sweep,
      true,
      Paint()..color = colors.highlight.withValues(alpha: 0.14),
    );
    canvas.drawArc(
      rect,
      angA,
      sweep,
      false,
      Paint()
        ..color = colors.highlight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * px
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(joint, 2.2 * px, Paint()..color = colors.highlight);
  }

  /// İzometrik tutuşlarda anahtar eklem açısı (°).
  void _paintAngleLabel(
    Canvas canvas,
    _Skeleton s,
    double scale,
    Offset offset,
  ) {
    final (joint, a, b) = _jointTriple(s);
    final ua = _unit(a - joint);
    final ub = _unit(b - joint);
    final cosv = _dot(ua, ub).clamp(-1.0, 1.0);
    final deg = (math.acos(cosv) * 180 / math.pi).round();
    var bis = ua + ub;
    bis = bis.distance < 1e-3 ? _perp(ua) : _unit(bis);
    final anchor = (joint + bis * 0.14) * scale + offset;
    final painter = TextPainter(
      text: TextSpan(text: '$deg°', style: colors.labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      anchor - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _FormPainter old) =>
      old.animation != animation ||
      old.spec != spec ||
      old.colors != colors ||
      old.front != front ||
      old.grip != grip ||
      old.topInset != topInset ||
      old.handMode != handMode ||
      old.variant != variant ||
      old.mirror != mirror ||
      old.walk != walk ||
      old.live != live ||
      !_sameIntensity(old.intensity, intensity);

  static bool _sameIntensity(Map<_Part, double> a, Map<_Part, double> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------------------
// Tutuş & duruş (ön perspektif genişlikleri, avuç yönü)
// ---------------------------------------------------------------------------

enum _Palm {
  over('Üstten'),
  under('Alttan'),
  neutral('Nötr');

  const _Palm(this.label);
  final String label;
}

/// Ön perspektifte ellerin / ayakların yanal yerleşimi. Mesafeler figür
/// biriminde, gövde ortasından (omuz yarı genişliği [_shHalf] = 0.105).
class _Grip {
  const _Grip(
    this.hx0, {
    double? hx1,
    this.flare = 0.06,
    this.palm = _Palm.over,
    this.stance = 0.085,
    this.cableLat = 0,
    this.fingers = _Fingers.forward,
    this.fly,
    this.kneeOut = 0.12,
    this.tucked = false,
    this.asym = FormAsymmetry.none,
    this.widthText,
    this.palmText,
  }) : _hx1 = hx1;

  /// Başlangıçta el yarı aralığı.
  final double hx0;
  final double? _hx1;

  /// Dirsek bükülünce yana açılma miktarı (negatif: gövdeye yakın).
  final double flare;
  final _Palm palm;

  /// Ayak yarı aralığı.
  final double stance;

  /// Kablo makaralarının yanal konumu (0: ortada tek makara).
  final double cableLat;

  /// Zemin itişlerinde parmak yönü.
  final _Fingers fingers;

  /// Açış (fly / raise) yörüngesi: kolun omuzdan 3B yönü Başlangıç ve
  /// Bitiş arasında küresel enterpolasyonla (açısal) döner; dirsek açısı
  /// sabit kalır. Doluysa ön görünümde kol bu yörüngeden çözülür.
  final _Fly? fly;

  /// Ön görünümde dizin dışa açılma payı (Sumo'da artar).
  final double kneeOut;

  /// Dirsekler gövdeye bitişik (elmas / dar tutuş).
  final bool tucked;

  /// Tek taraflı varyasyon: destek uzvu düz uzanır.
  final FormAsymmetry asym;

  /// Rozet metni geçersiz kılmaları (ör. "Tek El", "Omuz Genişliği").
  final String? widthText;
  final String? palmText;

  double get hx1 => _hx1 ?? hx0;

  _Grip copyWith({
    double? hx0,
    double? hx1,
    double? flare,
    double? stance,
    _Fingers? fingers,
    double? kneeOut,
    bool? tucked,
    FormAsymmetry? asym,
  }) => _Grip(
    hx0 ?? this.hx0,
    hx1: hx1 ?? _hx1,
    flare: flare ?? this.flare,
    palm: palm,
    stance: stance ?? this.stance,
    cableLat: cableLat,
    fingers: fingers ?? this.fingers,
    fly: fly,
    kneeOut: kneeOut ?? this.kneeOut,
    tucked: tucked ?? this.tucked,
    asym: asym ?? this.asym,
    widthText: widthText,
    palmText: palmText,
  );
  double hx(double t) => hx0 + (hx1 - hx0) * t;

  String get palmLabel => palmText ?? palm.label;

  String get widthLabel {
    if (widthText != null) return widthText!;
    final w = math.max(hx0, hx1 == hx0 ? hx0 : math.min(hx0, hx1));
    if (w < 0.07) return 'Dar';
    if (w <= 0.145) return 'Normal';
    return 'Geniş';
  }

  String get stanceLabel {
    if (stance < 0.06) return 'Dar';
    if (stance <= 0.10) return 'Normal';
    return 'Geniş';
  }

  @override
  bool operator ==(Object other) =>
      other is _Grip &&
      other.hx0 == hx0 &&
      other.hx1 == hx1 &&
      other.flare == flare &&
      other.palm == palm &&
      other.stance == stance &&
      other.cableLat == cableLat &&
      other.fingers == fingers &&
      other.fly == fly &&
      other.kneeOut == kneeOut &&
      other.tucked == tucked &&
      other.asym == asym &&
      other.widthText == widthText &&
      other.palmText == palmText;

  @override
  int get hashCode => Object.hash(
    hx0,
    hx1,
    flare,
    palm,
    stance,
    cableLat,
    fingers,
    fly,
    kneeOut,
    tucked,
    asym,
    widthText,
    palmText,
  );
}

const double _shHalf = 0.105;
const double _hipHalf = 0.075;
const double _cx = 0.5;

/// Hareket bazlı tutuş (varyasyon farkları burada).
const Map<String, _Grip> _idGrips = {
  // Geniş / elmas / archer genişlikleri FormKinematics ölçeklerinden gelir
  // (bkz. [_resolveGrip]).
  'standard_push_up': _Grip(0.115, flare: 0.07),
  'knee_push_up': _Grip(0.115, flare: 0.07),
  'incline_push_up': _Grip(0.12, flare: 0.07),
  'decline_push_up': _Grip(0.115, flare: 0.07),
  'pseudo_planche_push_up': _Grip(0.10, flare: 0.01, fingers: _Fingers.back),
  '90_degree_push_up': _Grip(0.10, flare: 0.01, fingers: _Fingers.back),
  'standard_pull_up': _Grip(0.16, flare: 0.10),
  'one_arm_pull_up': _Grip(
    0.02,
    flare: 0.04,
    palm: _Palm.neutral,
    widthText: 'Tek El',
    palmText: 'Nötr/Üstten',
  ),
  'pull_up_hold_top': _Grip(0.16, flare: 0.10),
  'chin_up': _Grip(0.10, flare: 0.015, palm: _Palm.under),
  'chin_up_hold_top': _Grip(0.10, flare: 0.015, palm: _Palm.under),
  'muscle_up': _Grip(0.14, flare: 0.08),
  'towel_dead_hang': _Grip(0.14, palm: _Palm.neutral),
  'barbell_curl': _Grip(0.13, flare: 0, palm: _Palm.under),
  'hammer_curl': _Grip(
    0.17,
    flare: 0,
    palm: _Palm.neutral,
    widthText: 'Omuz Genişliği',
  ),
  // Kollar omuz altında gövdeye yakın sarkar (yanlara açılmaz).
  'incline_dumbbell_curl': _Grip(0.115, flare: 0, palm: _Palm.under),
  'wrist_curl': _Grip(0.10, flare: 0, palm: _Palm.under),
  'single_arm_dumbbell_row': _Grip(0.11, flare: 0.02, palm: _Palm.neutral),
  'seated_dumbbell_shoulder_press': _Grip(0.17, flare: 0.09),
  'incline_dumbbell_press': _Grip(0.15, flare: 0.08),
};

_Grip _gripFor(String id, _Variant v) => _idGrips[id] ?? _variantGrip(v);

/// Varyasyon kinematiğini ön görünüm tutuşuna uygular: el / ayak yarı
/// aralığı standart kalıbın katsayısı (Geniş 1.6×, Elmas 0.4×), dirsek /
/// diz açılması ve tek taraflı destek uzvu.
_Grip _resolveGrip(Exercise exercise, _Variant v) {
  final base = _gripFor(exercise.id, v);
  if (base.fly != null) return base;
  final k = FormKinematics.of(exercise);
  if (k.isStandard) return base;
  final std = _variantGrip(v);
  final gs = k.gripWidthScale;
  final narrowPush =
      k.isNarrowGrip && _specFor(v).category == _Category.horizontalPush;
  return base.copyWith(
    hx0: gs != 1 ? std.hx0 * gs : null,
    hx1: gs != 1 ? std.hx1 * gs : null,
    flare: k.elbowFlareScale != 1 ? std.flare * k.elbowFlareScale : null,
    stance: k.stanceWidthScale != 1 ? std.stance * k.stanceWidthScale : null,
    kneeOut: 0.12 * k.kneeFlareScale,
    tucked: k.elbowFlareScale < 1,
    fingers: narrowPush && gs <= FormKinematics.kDiamondScale
        ? _Fingers.inward
        : null,
    asym: k.asymmetry,
  );
}

_Grip _variantGrip(_Variant v) {
  switch (v) {
    case _Variant.pushUp:
    case _Variant.inclinePushUp:
    case _Variant.kneePushUp:
    case _Variant.declinePushUp:
      return const _Grip(0.115, flare: 0.07);
    case _Variant.pseudoPlanchePushUp:
    case _Variant.tuckPlanche:
      return const _Grip(0.10, flare: 0.01);
    case _Variant.plancheLean:
      return const _Grip(0.10, flare: 0.01, fingers: _Fingers.back);
    case _Variant.pikePushUp:
      // Eller omuz genişliğinde zeminde; dirsekler gövdeden ayrı bükülür.
      return const _Grip(0.14, flare: 0.08);
    case _Variant.handstandPushUp:
      return const _Grip(0.13, flare: 0.08);
    case _Variant.dip:
    case _Variant.supportHold:
    case _Variant.lSit:
      return const _Grip(0.13, flare: 0.01, palm: _Palm.neutral);
    case _Variant.pullUp:
    case _Variant.pullUpHold:
    case _Variant.hangingLegRaise:
    case _Variant.tuckFrontLever:
    case _Variant.frontLeverRaise:
      return const _Grip(0.16, flare: 0.10);
    case _Variant.muscleUp:
      return const _Grip(0.14, flare: 0.08);
    case _Variant.deadHang:
      return const _Grip(0.14, palm: _Palm.neutral);
    case _Variant.latPulldown:
      return const _Grip(0.22, flare: 0.12, stance: 0.10);
    case _Variant.australianRow:
      return const _Grip(0.15, flare: 0.08);
    case _Variant.bentRow:
      return const _Grip(0.14, flare: 0.06);
    case _Variant.dbRow:
      return const _Grip(0.11, flare: 0.02, palm: _Palm.neutral);
    case _Variant.seatedRow:
      return const _Grip(0.04, flare: 0.05, palm: _Palm.neutral);
    case _Variant.facePull:
      return const _Grip(0.04, hx1: 0.20, flare: 0.12, palm: _Palm.neutral);
    case _Variant.rearFly:
      return const _Grip(
        0.10,
        hx1: 0.40,
        flare: 0,
        palm: _Palm.neutral,
        fly: _Fly(
          _V3(0.05, 0.99, 0.12),
          _V3(0.97, 0.05, -0.22),
          elbow: 165,
          pole: _V3(0, 0.8, 0.5),
        ),
      );
    case _Variant.uprightRow:
      return const _Grip(0.06, flare: 0.14);
    case _Variant.shrug:
      return const _Grip(0.20, flare: 0, palm: _Palm.neutral);
    case _Variant.overheadPress:
      return const _Grip(0.14, flare: 0.08);
    case _Variant.dbShoulderPress:
      return const _Grip(0.17, flare: 0.09);
    case _Variant.lateralRaise:
      // Kollar yanlardan omuz hizasına (dirsekler hafif bükülü).
      return const _Grip(
        0.13,
        hx1: 0.405,
        flare: 0,
        palm: _Palm.neutral,
        fly: _Fly(
          _V3(0.10, 0.99, 0.05),
          _V3(0.99, -0.05, 0.10),
          elbow: 165,
          pole: _V3(0, 0.6, -0.8),
        ),
      );
    case _Variant.benchPress:
      return const _Grip(0.17, flare: 0.08);
    case _Variant.inclineBenchPress:
      return const _Grip(0.15, flare: 0.08);
    case _Variant.machineChestPress:
      return const _Grip(0.15, flare: 0.07, palm: _Palm.neutral);
    case _Variant.flyHighToLow:
      // Kollar yan-yukarı ~115° açık, dirsek ~155° sabit; tüm kol omuzdan
      // aşağı ve içe süpürülür (addüksiyon), eller göğüs altı / karın üstü
      // merkezinde birleşir.
      return const _Grip(
        0.40,
        hx1: 0.035,
        flare: 0,
        palm: _Palm.neutral,
        cableLat: 0.52,
        fly: _Fly(_V3(0.906, -0.423, 0.15), _V3(-0.28, 0.66, 0.70)),
      );
    case _Variant.flyMid:
      // Mid / dambıl / pec deck: dirsek ~150° sabit, kol omuz hizasında
      // yataydan göğüs merkezine kapanır.
      return const _Grip(
        0.40,
        hx1: 0.035,
        flare: 0,
        palm: _Palm.neutral,
        cableLat: 0.55,
        fly: _Fly(_V3(0.99, 0.10, 0.08), _V3(-0.28, 0.25, 0.93), elbow: 150),
      );
    case _Variant.flyLowToHigh:
      // Yanlara ve aşağı ~40° açık → yukarı ve içe, üst göğüs / sternum
      // hizasında birleşir (kalçaya inmez).
      return const _Grip(
        0.30,
        hx1: 0.035,
        flare: 0,
        palm: _Palm.neutral,
        cableLat: 0.52,
        fly: _Fly(_V3(0.707, 0.707, 0.10), _V3(-0.28, 0.20, 0.93), elbow: 160),
      );
    case _Variant.squat:
      return const _Grip(0.10, palm: _Palm.neutral, stance: 0.11);
    case _Variant.backSquat:
      return const _Grip(0.22, flare: 0.05, stance: 0.12);
    case _Variant.frontSquat:
      return const _Grip(0.12, flare: 0.06, stance: 0.11);
    case _Variant.boxJump:
      return const _Grip(0.13, palm: _Palm.neutral, stance: 0.09);
    case _Variant.lunge:
    case _Variant.bulgarianSplitSquat:
      return const _Grip(0.16, flare: 0, palm: _Palm.neutral, stance: 0.07);
    case _Variant.pistolSquat:
    case _Variant.shrimpSquat:
      return const _Grip(0.10, palm: _Palm.neutral, stance: 0.05);
    case _Variant.legPress:
      return const _Grip(0.17, palm: _Palm.neutral, stance: 0.09);
    case _Variant.legExtension:
      return const _Grip(0.17, palm: _Palm.neutral, stance: 0.07);
    case _Variant.calfRaise:
      return const _Grip(0.16, flare: 0, palm: _Palm.neutral, stance: 0.06);
    case _Variant.seatedCalfRaise:
      return const _Grip(0.12, palm: _Palm.neutral, stance: 0.07);
    case _Variant.wallSit:
      return const _Grip(0.15, palm: _Palm.neutral, stance: 0.10);
    case _Variant.deadlift:
    case _Variant.romanianDeadlift:
      return const _Grip(0.13, flare: 0.02, stance: 0.08);
    case _Variant.backExtension:
      return const _Grip(0.05, flare: 0.08, palm: _Palm.neutral);
    case _Variant.hipThrust:
      return const _Grip(0.20, flare: 0.04, stance: 0.10);
    case _Variant.gluteBridge:
      return const _Grip(0.16, flare: 0, palm: _Palm.neutral, stance: 0.09);
    case _Variant.legCurl:
      return const _Grip(0.14, palm: _Palm.neutral);
    case _Variant.nordicCurl:
      return const _Grip(0.06, palm: _Palm.neutral);
    case _Variant.curl:
      return const _Grip(0.13, flare: 0, palm: _Palm.under);
    case _Variant.dumbbellCurl:
      return const _Grip(0.17, flare: 0, palm: _Palm.under);
    case _Variant.wristCurl:
      return const _Grip(0.10, flare: 0, palm: _Palm.under);
    case _Variant.pushdown:
      return const _Grip(0.05, flare: 0.02);
    case _Variant.skullCrusher:
      return const _Grip(0.06, flare: 0.02);
    case _Variant.overheadExtension:
      return const _Grip(0.03, flare: 0.03, palm: _Palm.neutral);
    case _Variant.crunch:
      return const _Grip(0.06, flare: 0.14, palm: _Palm.neutral);
    case _Variant.cableCrunch:
      return const _Grip(0.04, flare: 0.05, palm: _Palm.neutral);
    case _Variant.abWheel:
      return const _Grip(0.07, flare: 0.02);
    case _Variant.pallofPress:
      return const _Grip(0.0, flare: 0.04, palm: _Palm.neutral, cableLat: 0.55);
    case _Variant.plank:
      return const _Grip(0.09, flare: 0.0, palm: _Palm.over);
    case _Variant.sidePlank:
      return const _Grip(0.11, flare: 0.0);
    case _Variant.hollowHold:
      return const _Grip(0.10, flare: 0, palm: _Palm.neutral, stance: 0.04);
    case _Variant.archHold:
      return const _Grip(0.14, flare: 0, stance: 0.06);
  }
}

/// İki tarafı sırayla çalışan hareketler (Archer / Typewriter, hamleler):
/// animasyonun her tam döngüsünde çalışan taraf değişir.
bool _alternatesFor(Exercise exercise, _Variant v) {
  if (FormKinematics.of(exercise).asymmetry == FormAsymmetry.arm) return true;
  if (v != _Variant.lunge) return false;
  final key = _normalize('${exercise.id} ${exercise.name}');
  return !key.contains('shrimp') &&
      (key.contains('lunge') || key.contains('hamle'));
}

/// Yürüyen hamle: adımlar arası ileri yürüyüş akışı (arka bacak öne
/// savrulur, zemin geriye kayar).
bool _walkingFor(Exercise exercise, _Variant v) {
  if (v != _Variant.lunge) return false;
  final key = _normalize('${exercise.id} ${exercise.name}');
  return key.contains('walking') || key.contains('yuruyen');
}

/// Tutuş genişliği / dirsek açısının kritik olduğu varyasyonlar önden açılır.
bool _defaultFront(Exercise exercise, _Variant v) {
  final key = _normalize('${exercise.id} ${exercise.name}');
  const keys = [
    'wide',
    'diamond',
    'close grip',
    'chin up',
    'pull up',
    'lat pulldown',
    'lateral raise',
    'front raise',
    'fly',
    'crossover',
    'pec deck',
    'face pull',
  ];
  // Alçak bar altında eğik gövde ve göğsün bara çekilişi yandan net görünür.
  if (v == _Variant.australianRow ||
      key.contains('australian') ||
      key.contains('inverted row')) {
    return false;
  }
  if (keys.any(key.contains)) return true;
  return v == _Variant.latPulldown ||
      v == _Variant.lateralRaise ||
      v == _Variant.flyHighToLow ||
      v == _Variant.flyMid ||
      v == _Variant.flyLowToHigh ||
      v == _Variant.facePull ||
      // Omuz elevasyonu (shrug) ve yandan gelen kabloya karşı anti-rotasyon
      // (pallof) önden net okunur.
      v == _Variant.shrug ||
      v == _Variant.pallofPress;
}

/// Bacak ağırlıklı hareketlerde gösterge ayak aralığını gösterir.
bool _isStanceMode(_Variant v) =>
    _specFor(v).category == _Category.squat || v == _Variant.wallSit;

/// Sol üstteki kompakt tutuş & duruş göstergesi.
class _GripIndicator extends StatelessWidget {
  const _GripIndicator({
    required this.grip,
    required this.mode,
    required this.stance,
    required this.onBar,
  });

  final _Grip grip;
  final _HandMode mode;
  final bool stance;
  final bool onBar;

  @override
  Widget build(BuildContext context) {
    final label = stance
        ? 'Ayak · ${grip.stanceLabel}'
        : '${grip.widthLabel} · ${grip.palmLabel}';
    return Semantics(
      label: stance
          ? 'Ayak aralığı ${grip.stanceLabel}'
          : 'Tutuş ${grip.widthLabel}, avuç yönü ${grip.palmLabel}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.hairline,
            width: AppSpace.hairline,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              height: 16,
              child: CustomPaint(
                painter: _GripGlyphPainter(
                  grip: grip,
                  mode: mode,
                  stance: stance,
                  onBar: onBar,
                  line: onBar ? AppColors.textMuted : AppColors.hairlineStrong,
                  tick: AppColors.textMuted,
                  mark: AppColors.textHigh,
                  gap: AppColors.surface,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              style: AppText.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMid,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Göstergedeki mini el ikonları: tuvaldeki el formlarıyla aynı tutuş dili
/// (zeminde parmak yönü, barda boğum / parmak ucu / başparmak).
class _GripGlyphPainter extends CustomPainter {
  const _GripGlyphPainter({
    required this.grip,
    required this.mode,
    required this.stance,
    required this.onBar,
    required this.line,
    required this.tick,
    required this.mark,
    required this.gap,
  });

  final _Grip grip;
  final _HandMode mode;
  final bool stance;
  final bool onBar;
  final Color line;
  final Color tick;
  final Color mark;
  final Color gap;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    // 0.30 birim yanal mesafe = yarım genişlik.
    final kx = (size.width / 2 - 6) / 0.30;
    final fill = Paint()..color = mark;
    final cut = Paint()
      ..color = gap
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final markLine = Paint()
      ..color = mark
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final tickPaint = Paint()
      ..color = tick
      ..strokeWidth = 1;

    void baseLine(double y, double w) => canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = line
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round,
    );

    if (stance) {
      final y = size.height - 2;
      baseLine(y, 1);
      final ref = _hipHalf * kx;
      for (final x in [cx - ref, cx + ref]) {
        canvas.drawLine(Offset(x, y - 2), Offset(x, y - 4), tickPaint);
      }
      final hx = grip.stance.clamp(0.0, 0.29) * kx;
      for (final x in [cx - hx, cx + hx]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y - 4), width: 5, height: 7),
            const Radius.circular(2.5),
          ),
          fill,
        );
      }
      return;
    }

    final hx = grip.hx0.clamp(0.0, 0.29) * kx;
    final ref = _shHalf * kx;

    if (mode == _HandMode.floor) {
      // Zemin: avuç tabanı çizgide, parmak çizgileri yönü gösterir.
      final y = size.height - 2;
      baseLine(y, 1);
      for (final x in [cx - ref, cx + ref]) {
        canvas.drawLine(Offset(x, y - 2), Offset(x, y - 4), tickPaint);
      }
      final inward = grip.fingers == _Fingers.inward;
      final hands = inward ? [cx - 4.5, cx + 4.5] : [cx - hx, cx + hx];
      for (var i = 0; i < 2; i++) {
        final x = hands[i];
        final k = i == 0 ? -1.0 : 1.0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y - 3), width: 6, height: 5),
            const Radius.circular(1.5),
          ),
          fill,
        );
        for (var f = 0; f < 3; f++) {
          switch (grip.fingers) {
            case _Fingers.forward:
              final fx = x - 2 + f * 2;
              canvas.drawLine(Offset(fx, y - 5), Offset(fx, y - 9), markLine);
              break;
            case _Fingers.back:
              final fy = y - 1.5 - f * 1.8;
              canvas.drawLine(
                Offset(x + k * 3, fy),
                Offset(x + k * 6.5, fy),
                markLine,
              );
              break;
            case _Fingers.inward:
              final fx = x - k * 2 + f * k * 1.6;
              canvas.drawLine(
                Offset(fx, y - 5),
                Offset(cx - k * 0.4, y - 10 + f * 1.6),
                markLine,
              );
              break;
          }
        }
      }
      return;
    }

    // Bar / kavrama / serbest
    final barY = 5.0;
    if (mode == _HandMode.bar ||
        (mode == _HandMode.grip && grip.palm != _Palm.neutral)) {
      baseLine(barY, mode == _HandMode.bar ? 2 : 1.4);
    }
    for (final x in [cx - ref, cx + ref]) {
      canvas.drawLine(Offset(x, 1), Offset(x, 2.5), tickPaint);
    }
    for (var i = 0; i < 2; i++) {
      final x = i == 0 ? cx - hx : cx + hx;
      final k = i == 0 ? -1.0 : 1.0;
      if (grip.palm == _Palm.neutral) {
        // Nötr: dikey yumruk, başparmak üstte.
        final r = Rect.fromCenter(
          center: Offset(x, barY + 3),
          width: 4.5,
          height: 9,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(2)),
          fill,
        );
        canvas.drawLine(
          Offset(x - 2.5, r.top - 0.6),
          Offset(x + 2.5, r.top - 0.6),
          markLine,
        );
        continue;
      }
      final r = Rect.fromCenter(
        center: Offset(x, barY + 2.5),
        width: 7,
        height: 7.5,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        fill,
      );
      if (grip.palm == _Palm.over) {
        // Üstten: boğumlar üst kenarda.
        for (var f = 0; f < 3; f++) {
          final fx = r.left + 1.6 + f * 1.9;
          canvas.drawLine(
            Offset(fx, r.top + 1.6),
            Offset(fx, r.top + 1.7),
            cut..strokeWidth = 1.3,
          );
        }
      } else {
        // Alttan: kıvrık parmak uçları alt kenarda + dış yandan başparmak.
        canvas.drawLine(
          Offset(r.left + 1.2, r.bottom - 1.8),
          Offset(r.right - 1.2, r.bottom - 1.8),
          cut..strokeWidth = 1,
        );
        canvas.drawLine(
          Offset(x + k * 3.6, r.bottom - 2),
          Offset(x + k * 5.2, r.top - 1.2),
          markLine,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GripGlyphPainter old) =>
      old.grip != grip ||
      old.mode != mode ||
      old.stance != stance ||
      old.onBar != onBar ||
      old.line != line ||
      old.tick != tick ||
      old.mark != mark ||
      old.gap != gap;
}

// ---------------------------------------------------------------------------
// Ön perspektif (frontal) çizim
// ---------------------------------------------------------------------------

typedef _FrontArm = ({Offset sh, Offset el, Offset wr, double depth});
typedef _FrontLeg = ({
  Offset hip,
  Offset kn,
  Offset an,
  Offset toe,
  double thighDepth,
  double calfDepth,
});

/// Yan iskeletin ön düzleme izdüşümü: dikey konumlar yan görünümle aynı,
/// yanal konumlar tutuş / duruş tablosundan; yan görünümün yatay ekseni
/// derinliktir (kamera +x yönünden, sporcunun önünden bakar).
class _FrontRig {
  _FrontRig._({
    required this.arms,
    required this.legs,
    required this.top,
    required this.bottom,
    required this.headC,
    required this.torsoDepth,
    required this.headDepth,
    required this.sgn,
    required this.arms3,
    required this.legs3,
    required this.shift,
  });

  /// Ön görünüm 3B çözülür (yanal x, dikey y, derinlik z = yan görünümün
  /// yatay ekseni) ve ön düzleme izdüşürülür. Kol / bacak kemik boyları 3B'de
  /// her karede sabittir; dirsek ve diz kutup vektörüyle (bükülme yönü)
  /// konumlanır, iç açılar anatomik sınırlar içinde kalır.
  factory _FrontRig.from(
    _Skeleton s,
    _Grip grip,
    double t,
    _Variant variant, {
    bool mirror = false,
    bool sideLying = false,
  }) {
    final hx = grip.hx(t);
    // Alternatif tekrarda çalışan taraf. Sporcu kameraya bakar: ekranın
    // solu (−) sporcunun sağıdır. 1. yarı döngü sağ kol (−), 2. yarı sol (+).
    final ws = mirror ? 1.0 : -1.0;
    Offset proj(_V3 v) => Offset(_cx + v.x, v.y);
    final category = _specFor(variant).category;
    // Göğse kapanan itişlerde eller boyun / yüz bölgesine çıkmaz.
    final guardFace =
        category == _Category.horizontalPush || category == _Category.dips;

    final torsoDepth = (s.hip.dx + s.shoulder.dx) / 2;

    // Tek taraflı kol (Archer / Typewriter): gövde çalışan (+) kola doğru
    // kayar; destek kolu (−) aynı tutuş noktasına yana düz uzanır, çalışan
    // kol bükülür.
    var shift = 0.0;
    if (grip.asym == FormAsymmetry.arm && grip.fly == null) {
      final dy = s.arm.wrist.dy - s.shoulder.dy;
      final dz = s.arm.wrist.dx - s.shoulder.dx;
      const reach = _L.upperArm + _L.forearm - 0.003;
      final lat2 = reach * reach - dy * dy - dz * dz;
      if (lat2 > 0) {
        // Çalışan kolun bilek–omuz mesafesi dirsek alt sınırının altına
        // inmesin (el tutuş noktasında kalsın).
        const near = 0.105;
        final keep = math.sqrt(math.max(0.0, near * near - dy * dy - dz * dz));
        final maxShift = math.max(0.0, hx - _shHalf - keep);
        shift = (math.sqrt(lat2) - (hx - _shHalf)).clamp(0.0, maxShift) * ws;
      }
    }
    // Tek kol barfiks: çalışan omuz barın ortasındaki elin altına gelir.
    final oneArm = grip.asym == FormAsymmetry.oneArm && !sideLying;
    if (oneArm) shift = hx - _shHalf;

    final arms = <_FrontArm>[];
    final arms3 = <(_V3, _V3, _V3)>[];
    for (final k in const [1, -1]) {
      final kd = k.toDouble();
      final a = (k < 0 && s.farArmFree)
          ? _Arm(
              s.farArm.shoulder - _depth,
              s.farArm.elbow - _depth,
              s.farArm.wrist - _depth,
            )
          : s.arm;
      final sh3 = _V3(kd * _shHalf + shift, s.shoulder.dy, s.shoulder.dx);
      final fly = grip.fly;
      _V3 target;
      _V3 pole;
      if (sideLying) {
        // Yan plank (dik duruşta çözülür, sonra yatırılır): alt kol (+)
        // omuzdan yana 90° açılır, önkol öne (kameraya) uzanır → yatınca
        // dirsek omzun tam altında zemine dik dayanır. Üst kol (−) yana düz
        // uzanır → yatınca dikey yukarı.
        if (k > 0) {
          target = sh3 + const _V3(_L.upperArm, 0, _L.forearm);
          pole = const _V3(1, 0, -0.3);
        } else {
          target = sh3 + const _V3(-0.30, -0.02, 0);
          pole = const _V3(0, 0, 1);
        }
      } else if (variant == _Variant.backSquat) {
        // Back squat: eller barı omuz genişliğinin dışında üstten kavrar
        // (bilek barın hemen altında, parmaklar barın üstüne sarılır);
        // dirsekler aşağı ve hafif geriye iner. Bar gövdeyle birlikte
        // hareket ettiği için eller çömelme boyunca barda sabit kalır.
        final facing = _specFor(variant).facing;
        final bar = _backBarCenter(s, facing) - s.torsoDir * 0.015;
        target = _V3(kd * hx, bar.dy, bar.dx);
        pole = _V3(kd * 0.35, 1, -0.55);
      } else if (oneArm && k < 0) {
        // Serbest kol bardan ayrılır, gövde yanında sarkar.
        target = sh3 + const _V3(-0.035, 0.29, 0.03);
        pole = const _V3(-0.2, 0, 1);
      } else if (fly != null) {
        // Açış: kol yönü omuz ekseninde açısal (küresel) enterpole edilir,
        // dirsek açısı sabit → el–omuz mesafesi sabit.
        final dir = _slerp(fly.d0.mirror(kd), fly.d1.mirror(kd), t);
        target = sh3 + dir * _minReach(_L.upperArm, _L.forearm, fly.elbow);
        pole = fly.pole.mirror(kd);
      } else {
        target = _V3(oneArm ? hx : kd * hx, a.wrist.dy, a.wrist.dx);
        if (guardFace && target.y < sh3.y + 0.045 && target.x.abs() < 0.10) {
          target = _V3(target.x, sh3.y + 0.045, target.z);
        }
        pole = _armPole(variant, category, grip, kd, a);
      }
      final (el3, wr3) = _limb3(
        sh3,
        target,
        _L.upperArm,
        _L.forearm,
        pole,
        minInner: _Joint.elbowMin,
      );
      arms3.add((sh3, el3, wr3));
      // Gövde arkada, kollar önde; yalnızca el gövdenin belirgin arkasına
      // geçtiğinde (ör. bar ensede) kol gövdenin arkasında kalır.
      final behind = wr3.z < s.shoulder.dx - 0.06;
      final projected = (sh3.z + wr3.z) / 2 + 0.02;
      arms.add((
        sh: proj(sh3),
        el: proj(el3),
        wr: proj(wr3),
        depth: fly != null
            ? torsoDepth + 0.05
            : variant == _Variant.backSquat
            // Bar ensede: kollar gövdenin arkasından bara uzanır.
            ? torsoDepth - 0.005
            : (behind ? projected : math.max(projected, torsoDepth + 0.01)),
      ));
    }

    final legs = <_FrontLeg>[];
    final legs3 = <(_V3, _V3, _V3)>[];
    for (final k in const [1, -1]) {
      final kd = k.toDouble();
      // Hamlede öndeki (yakın) bacak sporcunun sağıdır (ekranın solu, −).
      final useFar =
          s.farLegFree && (variant == _Variant.lunge ? k > 0 : k < 0);
      final l = useFar
          ? _Leg(
              s.farLeg.hip - _depth,
              s.farLeg.knee - _depth,
              s.farLeg.ankle - _depth,
              s.farLeg.toe - _depth,
            )
          : s.leg;
      final hip3 = _V3(kd * _hipHalf + shift, l.hip.dy, l.hip.dx);
      // Tek taraflı bacak (Single-Leg / Bulgarian): destek bacağı (−) dizi
      // kilitli, yana açılmış düz uzanır; çalışan bacak bükülür.
      final support = grip.asym == FormAsymmetry.leg && k < 0;
      _V3 target;
      if (support) {
        final side = l.ankle - l.hip;
        final along = _V3(0, side.dy, side.dx).unit;
        const abd = 35 * math.pi / 180;
        final dir =
            (along * math.cos(abd) + _V3(kd * math.sin(abd), 0, 0)).unit;
        target = hip3 + dir * (_L.thigh + _L.shin);
      } else {
        // Yan plankta ayaklar birleşik → yatınca üst üste biner.
        final stance = sideLying ? 0.03 : grip.stance;
        target = _V3(kd * stance + shift, l.ankle.dy, l.ankle.dx);
      }
      // Diz, yan görünümdeki anatomik bükülme yönünü korur (+ dışa açılma).
      final mid = Offset.lerp(l.hip, l.ankle, 0.5)!;
      final e = l.knee - mid;
      final (kn3, an3) = _limb3(
        hip3,
        target,
        _L.thigh,
        _L.shin,
        _V3(kd * grip.kneeOut, e.dy, e.dx),
        minInner: _Joint.kneeMin,
      );
      legs3.add((hip3, kn3, an3));
      legs.add((
        hip: proj(hip3),
        kn: proj(kn3),
        an: proj(an3),
        toe: Offset(
          _cx + an3.x + kd * 0.012,
          support ? an3.y + 0.02 : math.max(l.toe.dy, an3.y + 0.02),
        ),
        thighDepth: (hip3.z + kn3.z) / 2 - 0.001,
        calfDepth: (kn3.z + an3.z) / 2 - 0.001,
      ));
    }

    final ys = s.shoulder.dy;
    final yh = s.hip.dy;
    final sgn = ys <= yh ? 1.0 : -1.0;
    final e = 0.055 * s.torsoDir.dx.abs();
    var top = ys - sgn * e;
    var bottom = yh + sgn * e;
    if ((bottom - top).abs() < 0.08) {
      final mid = (top + bottom) / 2;
      top = mid - sgn * 0.04;
      bottom = mid + sgn * 0.04;
    }
    return _FrontRig._(
      arms: arms,
      legs: legs,
      top: top,
      bottom: bottom,
      headC: Offset(_cx + shift, s.headCenter.dy),
      torsoDepth: torsoDepth,
      headDepth: s.headCenter.dx,
      sgn: sgn,
      arms3: arms3,
      legs3: legs3,
      shift: shift,
    );
  }

  /// Tek taraflı kolda gövdenin çalışan tarafa yanal kayması.
  final double shift;

  /// Gövde orta hattının x konumu.
  double get cx => _cx + shift;

  /// 3B eklem noktaları (yanal, dikey, derinlik): kemik boyu denetimi için.
  final List<(_V3, _V3, _V3)> arms3;
  final List<(_V3, _V3, _V3)> legs3;

  final List<_FrontArm> arms;
  final List<_FrontLeg> legs;

  /// Gövdenin omuz ve kalça kenarı (ters pozlarda top > bottom olabilir).
  final double top;
  final double bottom;
  final Offset headC;
  final double torsoDepth;
  final double headDepth;
  final double sgn;

  double get shoulderY => top;

  /// Gövde yerel koordinatı: v ∈ [-1, 1] yanal, u ∈ [0, 1] omuz→kalça.
  Offset tl(double v, double u) {
    final y = top + (bottom - top) * u;
    final half = u < 0.6
        ? 0.118 + (0.078 - 0.118) * (u / 0.6)
        : 0.078 + (0.088 - 0.078) * ((u - 0.6) / 0.4);
    return Offset(cx + v * half, y);
  }

  Iterable<Offset> get points sync* {
    for (final a in arms) {
      yield a.sh;
      yield a.el;
      yield a.wr;
    }
    for (final l in legs) {
      yield l.hip;
      yield l.kn;
      yield l.an;
      yield l.toe;
    }
    yield tl(-1.1, 0);
    yield tl(1.1, 1);
    yield headC + const Offset(0.06, 0.07);
    yield headC - const Offset(0.06, 0.07);
  }
}

extension _SidePlankView on _FormPainter {
  /// Yan plank: vücut göğsü kameraya dönük, yana yatmış hâlde çizilir.
  /// Figür önce dik duruşta 3B çözülür (alt kol yana 90° açık, önkol
  /// kameraya doğru; üst kol yana düz), sonra alt dirsek ile alt ayak aynı
  /// zemin çizgisine oturacak açıyla döndürülür. Böylece dirsek tam omzun
  /// altında zemine dik dayanır, omuz–kalça–ayak tek düz çizgide kalır,
  /// ayaklar üst üste biner ve üst kol dikey yukarı uzanır.
  ({_Skeleton s, double phi, double lift, _FrontRig rig}) _sidePlankFrame() {
    const pose = _Pose(
      hip: _hipStand,
      torso: -90,
      hand: _handHang,
      handRel: true,
      ankle: _ankleStand,
    );
    final s = _Skeleton.from(pose, spec.facing);
    final rig = _FrontRig.from(s, grip, 1, variant, sideLying: true);
    final el = rig.arms[0].el;
    final an = rig.legs[0].an;
    final phi = math.atan2(an.dy - el.dy, el.dx - an.dx);
    final lift = _floorY - 0.024 - _rotated(el, phi).dy;
    return (s: s, phi: phi, lift: lift, rig: rig);
  }

  Offset _rotated(Offset p, double phi) {
    final c = math.cos(phi), sn = math.sin(phi);
    return Offset(c * p.dx - sn * p.dy, sn * p.dx + c * p.dy);
  }

  void _paintSidePlank(Canvas canvas, Size size) {
    final f = _sidePlankFrame();
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in f.rig.points) {
      final q = _rotated(p, f.phi) + Offset(0, f.lift);
      minX = math.min(minX, q.dx);
      minY = math.min(minY, q.dy);
      maxX = math.max(maxX, q.dx);
      maxY = math.max(maxY, q.dy);
    }
    maxY = math.max(maxY, _floorY);
    final bounds = Rect.fromLTRB(
      minX,
      minY,
      maxX,
      maxY,
    ).inflate(_FormPainter._pad + 0.03);
    final availH = math.max(1.0, size.height - topInset);
    final scale = math.min(
      math.min(size.width / bounds.width, availH / bounds.height),
      availH / 0.8,
    );
    final dx = (size.width - bounds.width * scale) / 2 - bounds.left * scale;
    final dy =
        topInset + (availH - bounds.height * scale) / 2 - bounds.top * scale;
    final y = _floorY * scale + dy;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = colors.floor
        ..strokeWidth = 1,
    );
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    canvas.translate(0, f.lift);
    canvas.rotate(f.phi);
    _paintFrontScene(
      canvas,
      f.s,
      1 / scale,
      1.0,
      animation.value,
      sideLying: true,
    );
    canvas.restore();
  }
}

/// Pallof press: kablo tek bir yandan gelir (açışlarda iki yandan).
bool _oneSidedCableFor(_Variant v) => v == _Variant.pallofPress;

/// Ön görünüm kablo hatları (makara → el). Pallof'ta tek makara: kablo
/// yandan, kavranan sapın (iki elin ortası) hizasında yatay gelir;
/// anti-rotasyon direnci bu hattadır. Açışlarda iki yandan birer kablo.
List<(Offset, Offset)> _frontCableLines(
  Offset cable,
  _Grip grip,
  _Variant v,
  _FrontRig rig,
) {
  if (_oneSidedCableFor(v)) {
    final handle = Offset.lerp(rig.arms[0].wr, rig.arms[1].wr, 0.5)!;
    return [(Offset(_cx + grip.cableLat, handle.dy), handle)];
  }
  return [
    for (var i = 0; i < 2; i++)
      (
        Offset(_cx + (i == 0 ? 1 : -1) * grip.cableLat, cable.dy),
        rig.arms[i].wr,
      ),
  ];
}

extension _FrontView on _FormPainter {
  bool get _oneSidedCable => _oneSidedCableFor(variant);

  Rect _frontBounds() {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    void add(Offset o) {
      minX = math.min(minX, o.dx);
      minY = math.min(minY, o.dy);
      maxX = math.max(maxX, o.dx);
      maxY = math.max(maxY, o.dy);
    }

    for (final rising in [false, if (walk) true]) {
      for (var i = 0; i <= 6; i++) {
        final t = spec.isometric ? 1.0 : i / 6;
        final s = _Skeleton.from(_poseAt(t, rising: rising), spec.facing);
        final rig = _FrontRig.from(s, grip, t, variant, mirror: mirror);
        rig.points.forEach(add);
        if (_isBarbell) {
          for (final y in _barbellYs(s, rig)) {
            add(Offset(_cx - 0.42, y - 0.09));
            add(Offset(_cx + 0.42, y + 0.09));
          }
        }
      }
    }
    for (final p in spec.props) {
      switch (p.kind) {
        case _PropKind.bar:
          add(Offset(_cx - 0.38, p.a.dy - 0.12));
          add(Offset(_cx + 0.38, p.a.dy));
          break;
        case _PropKind.bench:
          add(Offset(_cx - 0.13, math.min(p.a.dy, p.b.dy)));
          break;
        case _PropKind.box:
          add(Offset(_cx - 0.24, p.a.dy));
          add(Offset(_cx + 0.24, p.b.dy));
          break;
        case _PropKind.parallelBars:
          add(Offset(_cx, p.b.dy));
          break;
        case _PropKind.towel:
          add(Offset(_cx - grip.hx0 - p.w, p.b.dy));
          add(Offset(_cx + grip.hx0 + p.w, p.b.dy));
          break;
        case _PropKind.wall:
        case _PropKind.pad:
          break;
      }
    }
    final cable = spec.cable;
    if (cable != null) {
      if (!_oneSidedCable) add(Offset(_cx - grip.cableLat - 0.02, cable.dy));
      add(Offset(_cx + grip.cableLat + 0.02, cable.dy));
    }
    if (spec.floor) add(Offset(minX, _floorY));
    // Ön görünüm daha dar; yanlarda nefes payı bırak.
    final r = Rect.fromLTRB(minX, minY, maxX, maxY).inflate(_FormPainter._pad);
    final minW = r.height * 0.9;
    return r.width >= minW
        ? r
        : Rect.fromCenter(center: r.center, width: minW, height: r.height);
  }

  bool get _isBarbell =>
      spec.load == _Load.barbell ||
      spec.load == _Load.barbellBack ||
      spec.load == _Load.barbellFront ||
      spec.load == _Load.barbellHip;

  List<double> _barbellYs(_Skeleton s, _FrontRig rig) {
    switch (spec.load) {
      case _Load.barbell:
        return [(rig.arms[0].wr.dy + rig.arms[1].wr.dy) / 2];
      case _Load.barbellBack:
        return [_backBarCenter(s, spec.facing).dy];
      case _Load.barbellFront:
        return [rig.top + 0.005 * rig.sgn];
      case _Load.barbellHip:
        return [s.hip.dy - 0.03];
      default:
        return const [];
    }
  }

  void _paintFrontScene(
    Canvas canvas,
    _Skeleton s,
    double px,
    double t,
    double pulseT, {
    bool sideLying = false,
  }) {
    final rig = _FrontRig.from(
      s,
      grip,
      t,
      variant,
      mirror: mirror,
      sideLying: sideLying,
    );
    final pulse = spec.isometric ? 0.5 + 0.5 * math.sin(pulseT * math.pi) : 1.0;
    final glowFactor = spec.isometric ? 0.45 + 0.55 * pulse : 1.0;
    final gap = Paint()
      ..color = colors.gap
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * px
      ..strokeJoin = StrokeJoin.round;
    final edge = Paint()
      ..color = Color.lerp(colors.highlight, Colors.black, 0.28)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * px;
    final glow = Paint()
      ..maskFilter = ui.MaskFilter.blur(BlurStyle.normal, 6 * px);
    Paint line(double w, [Color? c]) => Paint()
      ..color = c ?? colors.prop
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * px
      ..strokeCap = StrokeCap.round;

    void part(Path path, _Part? p, {bool skin = false}) {
      final ti = p == null ? 0.0 : (intensity[p] ?? 0);
      final color = skin
          ? colors.skin
          : (p == null ? colors.muscle : _fillFor(p, pulse));
      if (ti >= 0.6) {
        glow.color = colors.highlight.withValues(alpha: 0.35 * ti * glowFactor);
        canvas.drawPath(path, glow);
      }
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(path, gap);
      if (ti >= 0.6) canvas.drawPath(path, edge);
    }

    // ---- Arka plan ekipman
    for (final p in spec.props) {
      switch (p.kind) {
        case _PropKind.bench:
          final y0 = math.min(p.a.dy, p.b.dy);
          final y1 = math.max(p.a.dy, p.b.dy) + p.w;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(_cx - 0.13, y0, _cx + 0.13, y1),
              const Radius.circular(0.01),
            ),
            Paint()..color = colors.prop,
          );
          for (final x in [_cx - 0.10, _cx + 0.10]) {
            if (y1 < _floorY) {
              canvas.drawLine(Offset(x, y1), Offset(x, _floorY), line(2.5));
            }
          }
          break;
        case _PropKind.box:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(_cx - 0.24, p.a.dy, _cx + 0.24, p.b.dy),
              const Radius.circular(0.012),
            ),
            line(2),
          );
          break;
        case _PropKind.parallelBars:
          final y = p.a.dy + 0.016;
          final hx = grip.hx(t);
          for (final k in const [-1, 1]) {
            final x = _cx + k * hx;
            canvas.drawLine(Offset(x, y), Offset(x, p.b.dy), line(2.5));
          }
          break;
        case _PropKind.bar:
          final y = p.a.dy;
          canvas.drawLine(
            Offset(_cx - 0.38, y),
            Offset(_cx + 0.38, y),
            line(4, colors.load),
          );
          for (final k in const [-1, 1]) {
            canvas.drawLine(
              Offset(_cx + k * 0.36, y),
              Offset(_cx + k * 0.36, y - 0.12),
              line(1.5),
            );
          }
          break;
        case _PropKind.towel:
          // İki havlu barın üzerinden sarkar; eller havluları dikey kavrar.
          final hx = grip.hx(t);
          for (final k in const [-1.0, 1.0]) {
            _paintTowel(
              canvas,
              Offset(_cx + k * hx, p.a.dy),
              Offset(_cx + k * hx, p.b.dy),
              p.w,
              px,
            );
          }
          break;
        case _PropKind.wall:
        case _PropKind.pad:
          break;
      }
    }
    final cable = spec.cable;
    if (cable != null) {
      for (final (anchor, to) in _frontCableLines(cable, grip, variant, rig)) {
        canvas.drawLine(anchor, to, line(1.2));
        canvas.drawCircle(anchor, 0.018, Paint()..color = colors.prop);
        canvas.drawCircle(anchor, 0.007, Paint()..color = colors.gap);
      }
    }
    if (spec.load == _Load.barbellBack) {
      _paintFrontBarbell(canvas, _barbellYs(s, rig).first, px);
    }

    // ---- Derinlik sıralı gövde parçaları (uzak → yakın)
    final items = <(double, void Function())>[];

    for (var i = 0; i < 2; i++) {
      final l = rig.legs[i];
      items.add((
        l.thighDepth,
        () {
          final dir = _unit(l.kn - l.hip);
          part(
            _limbPath(l.hip - dir * 0.02, l.kn, 0.06, 0.058, 0.037),
            _Part.thigh,
          );
        },
      ));
      items.add((
        l.calfDepth,
        () {
          final dir = _unit(l.an - l.kn);
          part(
            _limbPath(l.kn - dir * 0.01, l.an, 0.035, 0.041, 0.021),
            _Part.calf,
          );
          part(_limbPath(l.an, l.toe, 0.022, 0.021, 0.016), null, skin: true);
        },
      ));
    }

    items.add((
      rig.torsoDepth,
      () {
        final sg = rig.sgn;
        final top = rig.top;
        // Trapez (boyun–omuz arası)
        part(
          _smoothClosed([
            Offset(rig.cx - 0.03, top - sg * 0.04),
            Offset(rig.cx + 0.03, top - sg * 0.04),
            Offset(rig.cx + 0.10, top + sg * 0.008),
            Offset(rig.cx - 0.10, top + sg * 0.008),
          ]),
          _Part.traps,
        );
        final torso = _smoothClosed([
          rig.tl(-0.92, -0.01),
          rig.tl(0.92, -0.01),
          rig.tl(1.0, 0.18),
          rig.tl(1.0, 0.6),
          rig.tl(1.0, 1.0),
          rig.tl(-1.0, 1.0),
          rig.tl(-1.0, 0.6),
          rig.tl(-1.0, 0.18),
        ]);
        final regions = <(_Part, List<Offset>)>[
          for (final k in const [-1.0, 1.0]) ...[
            (
              _Part.pec,
              [
                rig.tl(k * 0.05, 0.02),
                rig.tl(k * 1.0, 0.02),
                rig.tl(k * 1.0, 0.30),
                rig.tl(k * 0.6, 0.40),
                rig.tl(k * 0.05, 0.38),
              ],
            ),
            (
              _Part.lats,
              [
                rig.tl(k * 0.74, 0.30),
                rig.tl(k * 1.1, 0.22),
                rig.tl(k * 1.1, 0.68),
                rig.tl(k * 0.80, 0.62),
              ],
            ),
          ],
          for (final k in const [-1.0, 1.0])
            (
              _Part.oblique,
              [
                rig.tl(k * 0.60, 0.44),
                rig.tl(k * 1.1, 0.40),
                rig.tl(k * 1.1, 0.96),
                rig.tl(k * 0.60, 0.96),
              ],
            ),
          (
            _Part.abs,
            [
              rig.tl(-0.42, 0.44),
              rig.tl(0.42, 0.44),
              rig.tl(0.42, 0.98),
              rig.tl(-0.42, 0.98),
            ],
          ),
        ];
        for (final r in regions) {
          final ti = intensity[r.$1] ?? 0;
          if (ti < 0.6) continue;
          glow.color = colors.highlight.withValues(
            alpha: 0.35 * ti * glowFactor,
          );
          canvas.drawPath(
            Path.combine(
              PathOperation.intersect,
              Path()..addPolygon(r.$2, true),
              torso,
            ),
            glow,
          );
        }
        canvas.drawPath(torso, Paint()..color = colors.muscle);
        canvas.save();
        canvas.clipPath(torso);
        for (final r in regions) {
          final path = Path()..addPolygon(r.$2, true);
          canvas.drawPath(path, Paint()..color = _fillFor(r.$1, pulse));
          canvas.drawPath(path, gap);
          if ((intensity[r.$1] ?? 0) >= 0.6) canvas.drawPath(path, edge);
        }
        canvas.restore();
        canvas.drawPath(torso, gap);
      },
    ));

    items.add((
      rig.headDepth,
      () {
        final hc = rig.headC;
        final neckBase = Offset(rig.cx, rig.top);
        part(
          _limbPath(
            neckBase,
            Offset.lerp(neckBase, hc, 0.7)!,
            0.028,
            0.026,
            0.026,
          ),
          null,
          skin: true,
        );
        part(
          _limbPath(
            hc - Offset(0, 0.058 * rig.sgn),
            hc + Offset(0, 0.06 * rig.sgn),
            0.036,
            0.05,
            0.04,
          ),
          null,
          skin: true,
        );
      },
    ));

    for (var i = 0; i < 2; i++) {
      final a = rig.arms[i];
      items.add((
        a.depth,
        () {
          final upper = _unit(a.el - a.sh);
          final fore = _unit(a.wr - a.el);
          part(
            _limbPath(a.el - fore * 0.01, a.wr, 0.027, 0.031, 0.018),
            _Part.forearm,
          );
          _drawAnatomicalHand(
            canvas,
            wrist: a.wr,
            fore: fore,
            frontView: true,
            side: i == 0 ? 1 : -1,
            far: false,
            px: px,
            mode: sideLying || (i == 1 && grip.asym == FormAsymmetry.oneArm)
                ? _HandMode.free
                : null,
          );
          part(
            _limbPath(a.sh + upper * 0.03, a.el, 0.033, 0.04, 0.025),
            _Part.upperArm,
          );
          // Deltoid: omuz merkezinden üst kolun %45'ine uzanan, üst kol
          // açısına hizalı, gövdeyle yumuşak birleşen sivrilen kapsül.
          // Başlangıç ucu omuz merkezinin içinde kalır; kol gövde önüne
          // kapandığında dışa taşmaz.
          final deltEnd = a.sh + (a.el - a.sh) * 0.45;
          part(
            _limbPath(a.sh + upper * 0.012, deltEnd, 0.03, 0.04, 0.024),
            _Part.delt,
          );
        },
      ));
    }

    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final it in items) {
      it.$2();
    }

    // ---- Ön plan yük / ekipman
    if (spec.load == _Load.barbell ||
        spec.load == _Load.barbellFront ||
        spec.load == _Load.barbellHip) {
      _paintFrontBarbell(canvas, _barbellYs(s, rig).first, px);
    }
    // Kavrayan el bar / tutamağın önünde kalır (başparmak kilidi görünsün).
    if (spec.load == _Load.barbell) {
      for (var i = 0; i < 2; i++) {
        final a = rig.arms[i];
        _drawAnatomicalHand(
          canvas,
          wrist: a.wr,
          fore: _unit(a.wr - a.el),
          frontView: true,
          side: i == 0 ? 1 : -1,
          far: false,
          px: px,
        );
      }
    }
    final fill = Paint()..color = colors.load;
    switch (spec.load) {
      case _Load.dumbbell:
        for (var i = 0; i < rig.arms.length; i++) {
          final a = rig.arms[i];
          final c = a.wr + _unit(a.wr - a.el) * 0.015;
          if (_hammerGrip) {
            // Sap önkola dik ve sagital düzlemde: önkol kameraya döndükçe
            // sap dikey (çekiç) görünür; kol sarkıkken uçtan görünür.
            final (_, el3, wr3) = rig.arms3[i];
            final f = wr3 - el3;
            final fl = math.sqrt(f.y * f.y + f.z * f.z);
            final v = fl < 1e-6 ? 0.0 : -f.z / fl;
            if (v.abs() * 0.05 > 0.012) {
              _paintDumbbellAxis(
                canvas,
                c,
                Offset(0, v.sign),
                const Offset(1, 0),
                0.05 * v.abs(),
                px,
              );
            } else {
              canvas.drawCircle(c, 0.03, fill);
              canvas.drawCircle(c, 0.009, Paint()..color = colors.gap);
            }
          } else if (grip.palm == _Palm.neutral) {
            canvas.drawCircle(c, 0.03, fill);
            canvas.drawCircle(c, 0.009, Paint()..color = colors.gap);
          } else {
            canvas.drawLine(
              c - const Offset(0.045, 0),
              c + const Offset(0.045, 0),
              line(3, colors.load),
            );
            for (final k in const [-1.0, 1.0]) {
              canvas.drawRRect(
                RRect.fromRectAndRadius(
                  Rect.fromCenter(
                    center: c + Offset(k * 0.045, 0),
                    width: 0.018,
                    height: 0.055,
                  ),
                  const Radius.circular(0.005),
                ),
                fill,
              );
            }
          }
        }
        break;
      case _Load.handle:
        final w0 = rig.arms[0].wr;
        final w1 = rig.arms[1].wr;
        if ((w0 - w1).distance < 0.16) {
          canvas.drawLine(w0, w1, line(3, colors.load));
        }
        for (final a in rig.arms) {
          canvas.drawCircle(a.wr, 0.012, fill);
        }
        break;
      case _Load.wheel:
        final c = Offset(_cx, _floorY - 0.045);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 0.05, height: 0.09),
            const Radius.circular(0.02),
          ),
          fill,
        );
        canvas.drawLine(
          c - const Offset(0.09, 0),
          c + const Offset(0.09, 0),
          line(2.5, colors.load),
        );
        break;
      case _Load.footPlate:
        final y = (rig.legs[0].an.dy + rig.legs[1].an.dy) / 2 - 0.03;
        canvas.drawLine(
          Offset(_cx - 0.22, y),
          Offset(_cx + 0.22, y),
          Paint()
            ..color = colors.load
            ..strokeWidth = 0.022
            ..strokeCap = StrokeCap.round,
        );
        break;
      case _Load.rollerBack:
      case _Load.rollerFront:
        // Önden: iki bileğin üzerinden geçen silindir ped.
        final l0 = rig.legs[0].an;
        final l1 = rig.legs[1].an;
        final y = (l0.dy + l1.dy) / 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              math.min(l0.dx, l1.dx) - 0.06,
              y - 0.022,
              math.max(l0.dx, l1.dx) + 0.06,
              y + 0.022,
            ),
            const Radius.circular(0.022),
          ),
          fill,
        );
        break;
      case _Load.none:
      case _Load.barbell:
      case _Load.barbellBack:
      case _Load.barbellFront:
      case _Load.barbellHip:
      case _Load.plateKnee:
        break;
    }
    for (final p in spec.props) {
      if (p.kind == _PropKind.parallelBars) {
        final hx = grip.hx(t);
        for (final k in const [-1, 1]) {
          canvas.drawCircle(
            Offset(_cx + k * hx, p.a.dy + 0.016),
            0.016,
            Paint()..color = colors.load,
          );
        }
      }
    }

    // ---- Anahtar eklem yayı (dirsek / omuz ön düzlemde anlamlı); alternatif
    // tekrarda çalışan (bükülen) kolda.
    if (sideLying) return;
    final a = rig.arms[!mirror && grip.asym == FormAsymmetry.arm ? 1 : 0];
    final triple = switch (spec.keyJoint) {
      _KeyJoint.elbow => (a.el, a.sh, a.wr),
      _KeyJoint.shoulder => (a.sh, a.sh + const Offset(0, 0.2), a.el),
      _ => null,
    };
    if (triple != null) _drawArc(canvas, triple.$1, triple.$2, triple.$3, px);
  }

  void _paintFrontBarbell(Canvas canvas, double y, double px) {
    final fill = Paint()..color = colors.load;
    canvas.drawLine(
      Offset(_cx - 0.42, y),
      Offset(_cx + 0.42, y),
      Paint()
        ..color = colors.load
        ..strokeWidth = 3 * px
        ..strokeCap = StrokeCap.round,
    );
    for (final k in const [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(_cx + k * 0.37, y),
            width: 0.035,
            height: 0.17,
          ),
          const Radius.circular(0.008),
        ),
        fill,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Anatomik el & tutuş
// ---------------------------------------------------------------------------

/// Elin hareketteki görevi.
enum _HandMode {
  /// Zemine / platforma basan avuç (şınav, plank).
  floor,

  /// Barı saran kavrama (barfiks, chin-up, muscle-up, pulldown).
  bar,

  /// Ağırlığı / tutamağı / paralel barı çevreleyen başparmak kilitli el.
  grip,

  /// Serbest, hafif yumruk.
  free,
}

/// Zemin itişlerinde parmakların yönü.
enum _Fingers {
  /// İleri (standart şınav).
  forward,

  /// Geriye / dışa dönük (pseudo planche).
  back,

  /// Merkeze dönük, iki el elmas oluşturur (diamond).
  inward,
}

_HandMode _handModeFor(_Variant v) {
  switch (v) {
    case _Variant.pushUp:
    case _Variant.inclinePushUp:
    case _Variant.kneePushUp:
    case _Variant.declinePushUp:
    case _Variant.pseudoPlanchePushUp:
    case _Variant.plancheLean:
    case _Variant.pikePushUp:
    case _Variant.handstandPushUp:
    case _Variant.plank:
    case _Variant.sidePlank:
    case _Variant.tuckPlanche:
    case _Variant.gluteBridge:
      return _HandMode.floor;
    case _Variant.pullUp:
    case _Variant.muscleUp:
    case _Variant.pullUpHold:
    case _Variant.hangingLegRaise:
    case _Variant.tuckFrontLever:
    case _Variant.frontLeverRaise:
    case _Variant.deadHang:
    case _Variant.australianRow:
    case _Variant.latPulldown:
      return _HandMode.bar;
    case _Variant.squat:
    case _Variant.boxJump:
    case _Variant.lunge:
    case _Variant.bulgarianSplitSquat:
    case _Variant.pistolSquat:
    case _Variant.shrimpSquat:
    case _Variant.calfRaise:
    case _Variant.wallSit:
    case _Variant.crunch:
    case _Variant.hollowHold:
    case _Variant.archHold:
    case _Variant.backExtension:
    case _Variant.nordicCurl:
      return _HandMode.free;
    default:
      return _HandMode.grip;
  }
}

extension _Dumbbell on _FormPainter {
  bool get _hammerGrip =>
      spec.load == _Load.dumbbell &&
      variant == _Variant.dumbbellCurl &&
      grip.palm == _Palm.neutral;

  /// Sapı [axis] yönünde (yarı uzunluk [half]) dambıl; plakalar [across]
  /// doğrultusunda.
  void _paintDumbbellAxis(
    Canvas canvas,
    Offset c,
    Offset axis,
    Offset across,
    double half,
    double px,
  ) {
    canvas.drawLine(
      c - axis * half,
      c + axis * half,
      Paint()
        ..color = colors.load
        ..strokeWidth = 0.012
        ..strokeCap = StrokeCap.round,
    );
    final plate = Paint()
      ..color = colors.load
      ..strokeWidth = 0.02
      ..strokeCap = StrokeCap.round;
    for (final k in const [-1.0, 1.0]) {
      final e = c + axis * (half * k);
      canvas.drawLine(e - across * 0.03, e + across * 0.03, plate);
    }
  }
}

extension _Towel on _FormPainter {
  /// Kalın kumaş şerit: barı saran düğüm, kıvrım çizgileri ve saçaklı uç.
  void _paintTowel(Canvas canvas, Offset a, Offset b, double w, double px) {
    final cloth = Color.lerp(colors.prop, colors.load, 0.4)!;
    final fold = Paint()
      ..color = Color.lerp(cloth, colors.gap, 0.45)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * px
      ..strokeCap = StrokeCap.round;
    final u = _unit(b - a);
    final n = _perp(u);
    final strip = Path()
      ..addPolygon([
        a - n * (w * 0.5),
        a + n * (w * 0.5),
        b + n * (w * 0.55),
        b - n * (w * 0.55),
      ], true);
    canvas.drawPath(strip, Paint()..color = cloth);
    canvas.drawPath(
      strip,
      Paint()
        ..color = colors.gap
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9 * px,
    );
    for (final f in const [-0.18, 0.18]) {
      canvas.drawLine(a + n * (w * f) + u * 0.02, b + n * (w * f), fold);
    }
    // Barı saran kat.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: a, width: w * 1.25, height: w * 0.9),
        Radius.circular(w * 0.3),
      ),
      Paint()..color = cloth,
    );
  }
}

extension _Hands on _FormPainter {
  /// Hareket tipine ve tutuş yönüne göre şekillenen el / bilek çizimi.
  /// [fore]: önkol yönü (dirsek → bilek, birim), [side]: ön görünümde
  /// ekran tarafı (+1 sağ, -1 sol).
  void _drawAnatomicalHand(
    Canvas canvas, {
    required Offset wrist,
    required Offset fore,
    required bool frontView,
    required int side,
    required bool far,
    required double px,
    _HandMode? mode,
  }) {
    // El figür ölçeğinde küçük kalır; okunurluk için ~1.4x büyütülür.
    // Zemin elinde ölçek, avuç tabanının zemine oturduğu noktadan yapılır.
    const hs = 1.4;
    final anchor = (mode ?? handMode) == _HandMode.floor
        ? Offset(wrist.dx, wrist.dy + 0.010)
        : wrist;
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.scale(hs);
    canvas.translate(-anchor.dx, -anchor.dy);
    _drawHandShape(
      canvas,
      wrist: wrist,
      fore: fore,
      frontView: frontView,
      side: side,
      far: far,
      px: px / hs,
      centerX: wrist.dx + (_cx - wrist.dx) / hs,
      mode: mode,
    );
    canvas.restore();
  }

  void _drawHandShape(
    Canvas canvas, {
    required Offset wrist,
    required Offset fore,
    required bool frontView,
    required int side,
    required bool far,
    required double px,
    required double centerX,
    _HandMode? mode,
  }) {
    final hm = mode ?? handMode;
    final base = Color.lerp(colors.skin, colors.load, 0.22)!;
    final skin = far ? Color.lerp(base, colors.gap, 0.35)! : base;
    final palmC = Color.lerp(skin, colors.gap, 0.38)!;
    final shade = Color.lerp(skin, colors.load, 0.55)!;
    final gap = Paint()
      ..color = colors.gap
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * px
      ..strokeJoin = StrokeJoin.round;
    void blob(Path p, Color c) {
      canvas.drawPath(p, Paint()..color = c);
      canvas.drawPath(p, gap);
    }

    void dot(Offset c, double r, Color col) {
      canvas.drawCircle(c, r, Paint()..color = col);
      canvas.drawCircle(c, r, gap);
    }

    Path rrect(Rect r, double radius) =>
        Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));

    final palm = grip.palm;
    final k = side.toDouble();

    if (!frontView) {
      switch (hm) {
        case _HandMode.floor:
          // Avuç tabanı zemine tam oturur; parmaklar zeminde uzanır.
          final dir = grip.fingers == _Fingers.back ? -1.0 : 1.0;
          final y = wrist.dy + 0.010;
          Offset p(double along, double up) =>
              Offset(wrist.dx + dir * along, y - up);
          blob(
            _smoothClosed([
              p(-0.015, 0.0),
              p(-0.017, 0.015),
              p(-0.002, 0.025),
              p(0.03, 0.02),
              p(0.05, 0.013),
              p(0.05, 0.0),
            ]),
            skin,
          );
          blob(
            _smoothClosed([
              p(0.045, 0.0),
              p(0.046, 0.012),
              p(0.07, 0.009),
              p(0.088, 0.005),
              p(0.091, 0.0),
            ]),
            skin,
          );
          canvas.drawLine(p(0.068, 0.009), p(0.07, 0.0), gap);
          blob(
            _limbPath(p(0.0, 0.013), p(0.036, 0.007), 0.007, 0.008, 0.005),
            palmC,
          );
          break;
        case _HandMode.bar:
          // Barı saran halka: bar kesiti ortada görünür.
          const r = 0.024;
          final ring = Path()
            ..addOval(Rect.fromCircle(center: wrist, radius: r + 0.008))
            ..addOval(Rect.fromCircle(center: wrist, radius: r - 0.008))
            ..fillType = PathFillType.evenOdd;
          canvas.drawPath(ring, Paint()..color = skin);
          canvas.drawPath(ring, gap);
          if (palm == _Palm.under) {
            // Alttan: kıvrılmış parmak uçları önde-altta, başparmak üstten
            // öne doğru barı kilitler.
            for (final a in const [20.0, 45.0, 70.0]) {
              dot(wrist + _polar(a, r + 0.004), 0.0062, palmC);
            }
            blob(
              _limbPath(
                wrist + _polar(-160, r + 0.003),
                wrist + _polar(-55, r + 0.009),
                0.0072,
                0.0085,
                0.006,
              ),
              skin,
            );
          } else {
            // Üstten (ya da nötr): parmak boğumları dışa / öne dönük.
            final angles = palm == _Palm.over
                ? const [-75.0, -45.0, -15.0]
                : const [-110.0, -80.0, -50.0];
            for (final a in angles) {
              dot(wrist + _polar(a, r + 0.007), 0.0068, shade);
            }
            blob(
              _limbPath(
                wrist + _polar(165, r),
                wrist + _polar(120, r + 0.004),
                0.0065,
                0.0075,
                0.0055,
              ),
              palmC,
            );
          }
          break;
        case _HandMode.grip:
          // Ağırlığı çevreleyen yumruk + başparmak kilidi.
          final n = _perp(fore);
          final up = n.dy <= 0 ? n : -n;
          final fist = _limbPath(
            wrist - fore * 0.004,
            wrist + fore * 0.036,
            0.021,
            0.024,
            0.02,
          );
          blob(fist, skin);
          canvas.drawLine(
            wrist + fore * 0.022 + up * 0.019,
            wrist + fore * 0.022 - up * 0.019,
            gap,
          );
          for (final f in const [0.008, 0.019, 0.03]) {
            dot(wrist + fore * f - up * 0.021, 0.0055, shade);
          }
          blob(
            _limbPath(
              wrist + up * 0.016 + fore * 0.002,
              wrist + up * 0.022 + fore * 0.03,
              0.0075,
              0.0085,
              0.006,
            ),
            palmC,
          );
          break;
        case _HandMode.free:
          blob(
            _limbPath(
              wrist - fore * 0.004,
              wrist + fore * 0.03,
              0.018,
              0.02,
              0.016,
            ),
            skin,
          );
          final n = _perp(fore);
          final up = n.dy <= 0 ? n : -n;
          blob(
            _limbPath(
              wrist + up * 0.012,
              wrist + up * 0.017 + fore * 0.022,
              0.006,
              0.007,
              0.005,
            ),
            palmC,
          );
          break;
      }
      return;
    }

    // ------------------------------------------------------- ön görünüm
    switch (hm) {
      case _HandMode.floor:
        final y = wrist.dy + 0.010;
        final x = wrist.dx;
        switch (grip.fingers) {
          case _Fingers.forward:
            // Avuç zeminde, parmaklar kameraya (ileri) bakar.
            blob(
              rrect(Rect.fromLTRB(x - 0.026, y - 0.024, x + 0.026, y), 0.01),
              skin,
            );
            for (var i = 0; i < 4; i++) {
              final fx = x - 0.018 + i * 0.012 + k * 0.002;
              blob(
                rrect(
                  Rect.fromCenter(
                    center: Offset(fx, y - 0.005),
                    width: 0.0105,
                    height: 0.012,
                  ),
                  0.005,
                ),
                skin,
              );
            }
            blob(
              _limbPath(
                Offset(x - k * 0.02, y - 0.016),
                Offset(x - k * 0.036, y - 0.004),
                0.0065,
                0.0075,
                0.0055,
              ),
              palmC,
            );
            break;
          case _Fingers.back:
            // Pseudo planche: bilek geriye döner, parmaklar dışa / yana.
            blob(
              rrect(
                Rect.fromLTRB(
                  math.min(x - k * 0.014, x + k * 0.03),
                  y - 0.022,
                  math.max(x - k * 0.014, x + k * 0.03),
                  y,
                ),
                0.009,
              ),
              skin,
            );
            for (var i = 0; i < 4; i++) {
              final fy = y - 0.0035 - i * 0.0052;
              blob(
                _limbPath(
                  Offset(x + k * 0.026, fy),
                  Offset(x + k * (0.058 - (i - 1.5).abs() * 0.006), fy),
                  0.0026,
                  0.0028,
                  0.0024,
                ),
                skin,
              );
            }
            blob(
              _limbPath(
                Offset(x, y - 0.006),
                Offset(x - k * 0.006, y + 0.002),
                0.006,
                0.0065,
                0.005,
              ),
              palmC,
            );
            break;
          case _Fingers.inward:
            // Elmas: iki elin başparmak ve işaret parmakları merkezde
            // birleşip elmas boşluk bırakır.
            final cx = centerX;
            blob(
              rrect(
                Rect.fromLTRB(
                  math.min(x + k * 0.014, x - k * 0.024),
                  y - 0.026,
                  math.max(x + k * 0.014, x - k * 0.024),
                  y,
                ),
                0.01,
              ),
              skin,
            );
            for (final f in const [(0.012, 0.024), (0.016, 0.016)]) {
              blob(
                _limbPath(
                  Offset(x - k * 0.02, y - f.$2 - 0.002),
                  Offset(cx + k * f.$1, y - f.$2 - 0.002),
                  0.0032,
                  0.0034,
                  0.003,
                ),
                skin,
              );
            }
            // İşaret parmağı (üst) ve başparmak (alt) merkezde buluşur.
            blob(
              _limbPath(
                Offset(x - k * 0.016, y - 0.026),
                Offset(cx + k * 0.003, y - 0.036),
                0.0035,
                0.0038,
                0.0032,
              ),
              skin,
            );
            blob(
              _limbPath(
                Offset(x - k * 0.014, y - 0.006),
                Offset(cx + k * 0.003, y - 0.002),
                0.0055,
                0.006,
                0.0045,
              ),
              palmC,
            );
            break;
        }
        break;
      case _HandMode.bar:
      case _HandMode.grip:
        final c = wrist;
        if (palm == _Palm.neutral) {
          // Nötr (çekiç) kavrama: dikey yumruk, başparmak üstte kilitli.
          blob(
            rrect(
              Rect.fromCenter(center: c, width: 0.034, height: 0.05),
              0.012,
            ),
            skin,
          );
          for (var i = 0; i < 3; i++) {
            final y = c.dy - 0.01 + i * 0.012;
            canvas.drawLine(
              Offset(c.dx - k * 0.004, y),
              Offset(c.dx + k * 0.017, y),
              gap,
            );
          }
          blob(
            _limbPath(
              Offset(c.dx + k * 0.012, c.dy - 0.026),
              Offset(c.dx - k * 0.012, c.dy - 0.03),
              0.0065,
              0.0072,
              0.0058,
            ),
            palmC,
          );
          break;
        }
        final under = palm == _Palm.under;
        blob(
          rrect(Rect.fromCenter(center: c, width: 0.05, height: 0.044), 0.013),
          under ? palmC : skin,
        );
        if (!under) {
          // Üstten: el sırtı kameraya, boğumlar üst kenarda dışa dönük.
          for (var i = 0; i < 4; i++) {
            final kx = c.dx - 0.018 + i * 0.012;
            dot(Offset(kx, c.dy - 0.015), 0.0058, shade);
            canvas.drawLine(
              Offset(kx + 0.006, c.dy - 0.008),
              Offset(kx + 0.006, c.dy + 0.016),
              gap,
            );
          }
        } else {
          // Alttan: avuç kameraya; kıvrılmış parmak uçları alt kenarda,
          // başparmak dış yandan barın üstüne kilitlenir.
          for (var i = 0; i < 4; i++) {
            final fx = c.dx - 0.018 + i * 0.012;
            dot(Offset(fx, c.dy + 0.015), 0.0056, skin);
          }
          canvas.drawLine(
            Offset(c.dx - 0.02, c.dy + 0.002),
            Offset(c.dx + 0.02, c.dy - 0.004),
            gap,
          );
          blob(
            _limbPath(
              Offset(c.dx + k * 0.022, c.dy + 0.012),
              Offset(c.dx + k * 0.03, c.dy - 0.02),
              0.0068,
              0.0078,
              0.006,
            ),
            skin,
          );
        }
        break;
      case _HandMode.free:
        final c = wrist + fore * 0.016;
        blob(
          rrect(Rect.fromCenter(center: c, width: 0.034, height: 0.04), 0.012),
          skin,
        );
        blob(
          _limbPath(
            c + Offset(-k * 0.012, -0.006),
            c + Offset(-k * 0.022, 0.006),
            0.0055,
            0.006,
            0.0048,
          ),
          palmC,
        );
        break;
    }
  }
}

// ---------------------------------------------------------------------------
// 3B kinematik yardımcıları (ön görünüm)
// ---------------------------------------------------------------------------

/// 3B vektör: x yanal (ekranda sağ +), y dikey (aşağı +), z derinlik
/// (yan görünümün yatay ekseni; sporcunun önü +).
class _V3 {
  const _V3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  _V3 operator +(_V3 o) => _V3(x + o.x, y + o.y, z + o.z);
  _V3 operator -(_V3 o) => _V3(x - o.x, y - o.y, z - o.z);
  _V3 operator *(double s) => _V3(x * s, y * s, z * s);
  double dot(_V3 o) => x * o.x + y * o.y + z * o.z;
  _V3 cross(_V3 o) =>
      _V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));
  _V3 get unit {
    final l = length;
    return l < 1e-9 ? const _V3(0, 1, 0) : this * (1 / l);
  }

  /// Sol / sağ kol için yanal bileşeni aynalar (k = ±1).
  _V3 mirror(double k) => _V3(x * k, y, z);

  @override
  bool operator ==(Object other) =>
      other is _V3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);
}

/// Açış hareketinin omuzdan kol yönleri (dışa +x, aşağı +y, öne +z) ve sabit
/// dirsek iç açısı.
class _Fly {
  const _Fly(
    this.d0,
    this.d1, {
    this.elbow = 155,
    this.pole = const _V3(0.3, 0.6, -0.7),
  });

  final _V3 d0;
  final _V3 d1;

  /// Dirsek iç açısı (derece), hareket boyunca sabit.
  final double elbow;

  /// Dirseğin bükülme yönü (dışa-aşağı-geri).
  final _V3 pole;

  @override
  bool operator ==(Object other) =>
      other is _Fly &&
      other.d0 == d0 &&
      other.d1 == d1 &&
      other.elbow == elbow &&
      other.pole == pole;

  @override
  int get hashCode => Object.hash(d0, d1, elbow, pole);
}

/// Birim yönler arasında küresel (açısal) enterpolasyon.
_V3 _slerp(_V3 a, _V3 b, double t) {
  final ua = a.unit;
  final ub = b.unit;
  final d = ua.dot(ub).clamp(-1.0, 1.0);
  final th = math.acos(d);
  if (th < 1e-4) return (ua + (ub - ua) * t).unit;
  final s = math.sin(th);
  return ua * (math.sin((1 - t) * th) / s) + ub * (math.sin(t * th) / s);
}

/// 3B iki kemikli çözüm: kemik boyları [a], [b] tam korunur; iç açı
/// [minInner]–180° aralığına kısıtlanır; orta eklem [pole] yönüne bükülür.
(_V3, _V3) _limb3(
  _V3 root,
  _V3 target,
  double a,
  double b,
  _V3 pole, {
  double minInner = 0,
}) {
  final d = target - root;
  var dist = d.length;
  final u = dist < 1e-9 ? pole.unit : d * (1 / dist);
  final lo = math.max((a - b).abs() + 1e-4, _minReach(a, b, minInner));
  dist = dist.clamp(lo, a + b - 1e-4);
  final end = root + u * dist;
  final cosB = ((a * a + dist * dist - b * b) / (2 * a * dist)).clamp(
    -1.0,
    1.0,
  );
  final sinB = math.sqrt(math.max(0.0, 1 - cosB * cosB));
  var p = pole - u * pole.dot(u);
  if (p.length < 1e-6) {
    p = u.cross(const _V3(0, 0, 1));
    if (p.length < 1e-6) p = u.cross(const _V3(1, 0, 0));
  }
  p = p.unit;
  return (root + (u * cosB + p * sinB) * a, end);
}

/// Ön görünümde dirseğin bükülme yönü.
_V3 _armPole(_Variant v, _Category c, _Grip grip, double k, _Arm side) {
  // Push-up / bench / chest press: dirsekler gövdeye ~45° yan-aşağı açılır
  // (omuz hizasının üstüne çıkmaz); diamond'da gövdeye yakın.
  if (c == _Category.horizontalPush) {
    // Elmas / dar tutuş: dirsekler kaburgaya bitişik, geriye doğru bükülür.
    // Eller ne kadar dışarıdaysa dirsek o kadar aşağı yönelir (omuz
    // hizasının üstüne çıkmaz).
    if (grip.tucked) {
      return _V3(k * 0.02, 0.26 + math.max(0.0, grip.hx0 - 0.046) * 10, -1);
    }
    return _V3(k * (grip.flare * 6).clamp(0.2, 0.9), 0.65, 0);
  }
  switch (v) {
    case _Variant.pullUp:
    case _Variant.pullUpHold:
    case _Variant.muscleUp:
    case _Variant.latPulldown:
      // Çekişte dirsekler gövde yanına (kaburga hizasına) iner; chin-up'ta
      // önde ve gövdeye yakın.
      return _V3(k * (grip.flare * 5).clamp(0.05, 0.8), 1.0, 0.15);
    case _Variant.overheadPress:
    case _Variant.dbShoulderPress:
      // Baş üstü itiş: dirsekler yan-aşağıdan başın iki yanına dikey uzanır.
      return _V3(k * 0.6, 0.8, 0.1);
    case _Variant.curl:
    case _Variant.dumbbellCurl:
    case _Variant.wristCurl:
      // Curl: dirsekler gövde yanında sabit; bükülme sagital düzlemde.
      final mid = Offset.lerp(side.shoulder, side.wrist, 0.5)!;
      final e = side.elbow - mid;
      return _V3(k * 0.04, e.dy, e.dx);
    default:
      // Yan görünümdeki anatomik bükülme yönü + hafif dışa.
      final mid = Offset.lerp(side.shoulder, side.wrist, 0.5)!;
      final e = side.elbow - mid;
      return _V3(k * 0.25, e.dy, e.dx);
  }
}

// ---------------------------------------------------------------------------
// Anatomi denetimi (testler için)
// ---------------------------------------------------------------------------

double _inner2(Offset j, Offset a, Offset b) {
  final ua = _unit(a - j);
  final ub = _unit(b - j);
  return math.acos(_dot(ua, ub).clamp(-1.0, 1.0)) * 180 / math.pi;
}

double _inner3(_V3 j, _V3 a, _V3 b) {
  final ua = (a - j).unit;
  final ub = (b - j).unit;
  return math.acos(ua.dot(ub).clamp(-1.0, 1.0)) * 180 / math.pi;
}

/// Başlangıç, orta ve bitiş karelerinde (t = 0, 0.5, 1) yan ve ön
/// görünümde kemik boylarını, eklem açı sınırlarını ve bükülme yönünü
/// denetler; ihlalleri açıklamalarıyla döner (boşsa sorun yok).
List<String> _anatomyViolations(Exercise exercise) {
  final v = _classify(exercise);
  final spec = _resolveSpec(exercise);
  final grip = _resolveGrip(exercise, v);
  final out = <String>[];
  const tol = 1e-6;
  void len(String what, double got, double want) {
    if ((got - want).abs() > tol) {
      out.add('$what boyu ${got.toStringAsFixed(5)} (beklenen $want)');
    }
  }

  void range(String what, double deg, double lo) {
    if (deg < lo - 1e-3 || deg > 180 + 1e-3) {
      out.add('$what açısı ${deg.toStringAsFixed(1)}° (sınır $lo–180°)');
    }
  }

  for (final t in const [0.0, 0.5, 1.0]) {
    final tag = '${exercise.id} t=$t';
    final s = _Skeleton.from(_Pose.lerp(spec.start, spec.end, t), spec.facing);
    final arms = [s.arm, if (s.farArmFree) s.farArm];
    for (final a in arms) {
      len('$tag yan üst kol', (a.elbow - a.shoulder).distance, _L.upperArm);
      len('$tag yan önkol', (a.wrist - a.elbow).distance, _L.forearm);
      range(
        '$tag yan dirsek',
        _inner2(a.elbow, a.shoulder, a.wrist),
        _Joint.elbowMin,
      );
      final c = _cross(a.elbow - a.shoulder, a.wrist - a.elbow) * -spec.facing;
      if (c < -1e-9) out.add('$tag yan dirsek ters kırılıyor');
    }
    // Zemin koruması: el bileği ve baş zemin çizgisinin altına inmez (baş
    // yarı yüksekliği baş yönüne göre: dikte 0.058, yatarken ~0.045).
    final headHalf = math.sqrt(
      math.pow(_L.head * s.headDir.dy, 2) + math.pow(0.045 * s.headDir.dx, 2),
    );
    if (spec.floor) {
      for (final a in [s.arm, s.farArm]) {
        if (a.wrist.dy > _floorY + 0.005) {
          out.add('$tag yan el bileği zeminin altında');
        }
      }
      if (s.headCenter.dy + headHalf > _floorY + 0.01) {
        out.add('$tag yan baş zeminin altında');
      }
    }
    final legs = [s.leg, if (s.farLegFree) s.farLeg];
    for (final l in legs) {
      len('$tag yan uyluk', (l.knee - l.hip).distance, _L.thigh);
      len('$tag yan baldır', (l.ankle - l.knee).distance, _L.shin);
      range('$tag yan diz', _inner2(l.knee, l.hip, l.ankle), _Joint.kneeMin);
      final c = _cross(l.knee - l.hip, l.ankle - l.knee) * spec.facing;
      if (c < -1e-9) out.add('$tag yan diz ters kırılıyor');
    }

    final rig = _FrontRig.from(s, grip, t, v);
    if (spec.floor && rig.headC.dy + headHalf > _floorY + 0.01) {
      out.add('$tag ön baş zeminin altında');
    }
    for (final (sh, el, wr) in rig.arms3) {
      if (spec.floor && wr.y > _floorY + 0.005) {
        out.add('$tag ön el bileği zeminin altında');
      }
      len('$tag ön üst kol', (el - sh).length, _L.upperArm);
      len('$tag ön önkol', (wr - el).length, _L.forearm);
      range('$tag ön dirsek', _inner3(el, sh, wr), _Joint.elbowMin);
      // Zemin itişleri (şınav): dirsekler omuz hizasının üstüne fırlamaz.
      // (Sırtüstü bench'te kollar zaten tavana doğru uzanır.)
      if (spec.category == _Category.horizontalPush &&
          grip.fly == null &&
          _handModeFor(v) == _HandMode.floor) {
        if (el.y < sh.y - 0.01) {
          out.add('$tag ön dirsek omuz hizasının üstünde');
        }
      }
      final guard =
          spec.category == _Category.horizontalPush ||
          spec.category == _Category.dips;
      if (guard &&
          grip.fly == null &&
          wr.x.abs() < 0.10 &&
          wr.y < sh.y + 0.04) {
        out.add('$tag ön el boyun / yüz bölgesinde');
      }
      if (grip.fly != null &&
          spec.category == _Category.horizontalPush &&
          t == 1.0 &&
          wr.y < sh.y + 0.03) {
        out.add('$tag açış bitişinde eller göğüs hizasının üstünde');
      }
    }
    for (final (hip, kn, an) in rig.legs3) {
      len('$tag ön uyluk', (kn - hip).length, _L.thigh);
      len('$tag ön baldır', (an - kn).length, _L.shin);
      range('$tag ön diz', _inner3(kn, hip, an), _Joint.kneeMin);
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Varyasyon geometrisi (testler için)
// ---------------------------------------------------------------------------

/// Figürün bir karedeki kilit noktaları (testler için).
typedef FormProbe = ({
  double floorY,
  Offset sideWrist,
  Offset sideFarWrist,
  Offset sideHead,
  Offset sideShoulder,
  Offset sideHip,
  Offset sideNearAnkle,
  Offset sideFarAnkle,
  double sideTorsoFromVerticalDeg,
  List<Offset> frontWrists,
  double frontTorsoX,
  (double, double) frontElbowInner,
  double? benchTiltDeg,
  Offset? barTop,
  bool towel,
  bool alternates,
  String gripLabel,
  Offset sideElbow,
  Offset sideHandDir,
  Offset sideNearKnee,
  Offset sideFarKnee,
  Offset sideFarToe,
  Offset? sideCable,
  List<(Offset, Offset)> frontCables,
});

FormProbe _probe(Exercise exercise, double t, bool mirrored) {
  final v = _classify(exercise);
  final spec = _resolveSpec(exercise);
  final grip = _resolveGrip(exercise, v);
  var pose = _Pose.lerp(spec.start, spec.end, t);
  if (mirrored && v == _Variant.lunge) pose = pose.swappedLegs();
  final s = _Skeleton.from(pose, spec.facing);
  final rig = _FrontRig.from(s, grip, t, v, mirror: mirrored);
  double inner(int i) {
    final (sh, el, wr) = rig.arms3[i];
    return _inner3(el, sh, wr);
  }

  final torso = s.shoulder - s.hip;
  double? tilt;
  Offset? bar;
  var towel = false;
  for (final p in spec.props) {
    switch (p.kind) {
      case _PropKind.bench:
        final d = p.b - p.a;
        tilt = math.atan2(d.dy, d.dx) * 180 / math.pi;
        break;
      case _PropKind.bar:
        bar = p.a;
        break;
      case _PropKind.towel:
        towel = true;
        break;
      default:
        break;
    }
  }
  return (
    floorY: _floorY,
    sideWrist: s.arm.wrist,
    sideFarWrist: s.farArm.wrist,
    sideHead: s.headCenter,
    sideShoulder: s.shoulder,
    sideHip: s.hip,
    sideNearAnkle: s.leg.ankle,
    sideFarAnkle: s.farLeg.ankle,
    sideTorsoFromVerticalDeg:
        math.atan2(torso.dx.abs(), -torso.dy) * 180 / math.pi,
    frontWrists: [for (final a in rig.arms) a.wr],
    frontTorsoX: rig.cx,
    frontElbowInner: (inner(0), inner(1)),
    benchTiltDeg: tilt,
    barTop: bar,
    towel: towel,
    alternates: _alternatesFor(exercise, v),
    gripLabel: '${grip.widthLabel} · ${grip.palmLabel}',
    sideElbow: s.arm.elbow,
    sideHandDir: s.handDir(s.arm),
    sideNearKnee: s.leg.knee,
    sideFarKnee: s.farLeg.knee,
    sideFarToe: s.farLeg.toe,
    sideCable: spec.cable,
    frontCables: spec.cable == null
        ? const []
        : _frontCableLines(spec.cable!, grip, v, rig),
  );
}

({
  FormKinematics kinematics,
  double bodyAngleTop,
  double bodyAngleBottom,
  double torsoAxis,
  double leanOffset,
  FormPlatform platform,
  double frontHandHalfWidth,
  double frontElbowHalfWidth,
  double frontStanceHalfWidth,
  (double, double) frontElbowInner,
  (double, double) frontKneeInner,
  double hipFlexion,
})
_geometry(Exercise exercise) {
  final v = _classify(exercise);
  final spec = _resolveSpec(exercise);
  final grip = _resolveGrip(exercise, v);
  _Skeleton sk(double t) =>
      _Skeleton.from(_Pose.lerp(spec.start, spec.end, t), spec.facing);
  final top = sk(0);
  final bottom = sk(1);

  // Ayak bileği → omuz çizgisinin yatayla açısı (+ baş yukarı).
  double bodyAngle(_Skeleton s) {
    final d = s.shoulder - s.leg.ankle;
    return math.atan2(-d.dy, d.dx * spec.facing) * 180 / math.pi;
  }

  final torso = bottom.shoulder - bottom.hip;
  final axis = math.atan2(torso.dy.abs(), torso.dx.abs()) * 180 / math.pi;

  var platform = FormPlatform.none;
  for (final p in spec.props) {
    if (p.kind != _PropKind.box) continue;
    final dHand = (p.a.dx - top.arm.wrist.dx).abs();
    final dFoot = (p.a.dx - top.leg.ankle.dx).abs();
    platform = dHand < dFoot ? FormPlatform.hands : FormPlatform.feet;
  }

  final rigTop = _FrontRig.from(top, grip, 0, v);
  final rigBottom = _FrontRig.from(bottom, grip, 1, v);
  // Tek taraflı kolda 1. yarı döngüde çalışan kol sporcunun sağı (indeks 1).
  final armSwap = grip.asym == FormAsymmetry.arm;
  double inner(int i) {
    final (sh, el, wr) = rigBottom.arms3[armSwap ? 1 - i : i];
    return _inner3(el, sh, wr);
  }

  double knee(int i) {
    final (hip, kn, an) = rigBottom.legs3[i];
    return _inner3(kn, hip, an);
  }

  final legDir = bottom.leg.ankle - bottom.hip;
  final hipFlex =
      180 - _inner2(bottom.hip, bottom.shoulder, bottom.hip + legDir);

  return (
    kinematics: FormKinematics.of(exercise),
    bodyAngleTop: bodyAngle(top),
    bodyAngleBottom: bodyAngle(bottom),
    torsoAxis: axis,
    leanOffset: (top.shoulder.dx - top.arm.wrist.dx) * spec.facing,
    platform: platform,
    frontHandHalfWidth: (rigTop.arms3[0].$3.x - rigTop.arms3[1].$3.x).abs() / 2,
    frontElbowHalfWidth:
        (rigBottom.arms3[0].$2.x - rigBottom.arms3[1].$2.x).abs() / 2,
    frontStanceHalfWidth:
        (rigTop.legs3[0].$3.x - rigTop.legs3[1].$3.x).abs() / 2,
    frontElbowInner: (inner(0), inner(1)),
    frontKneeInner: (knee(0), knee(1)),
    hipFlexion: hipFlex,
  );
}
