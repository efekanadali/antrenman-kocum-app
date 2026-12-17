// lib/domain/services/form_kinematics.dart
//
// Varyasyon bazlı kinematik parametreler ve "Biyomekanik Form Farkı" ipucu.
//
// Form önizlemesi hareketi önce genel kalıba (Yatay İtiş, Dikey Çekiş,
// Çömelme …) eşler; bu dosya aynı kalıp içindeki varyasyonları (geniş /
// dar tutuş, eğimli gövde, öne eğilme, ters-V, tek taraflı, kalça açılı)
// hareketin adından / id'sinden geometrik parametrelere çevirir. Çizici
// (`ExerciseFormPreview`) bu parametreleri Ön ve Yan görünüme uygular.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/enums/muscle_group.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';

/// Eğimli varyasyonda yükseltinin olduğu uç.
enum FormPlatform {
  none,

  /// Eller yükseltide (Incline).
  hands,

  /// Ayaklar yükseltide (Decline, Elevated Pike).
  feet,
}

/// Tek taraflı varyasyonda destek uzvu.
enum FormAsymmetry {
  none,

  /// Çalışan kol bükülür, destek kolu yana düz uzanır (Archer, Typewriter).
  arm,

  /// Çalışan bacak bükülür, destek bacağı düz uzanır (Single-Leg, Bulgarian).
  leg,

  /// Tek kol barı ortadan kavrar; diğer kol gövde yanında serbest (One Arm
  /// Pull-up).
  oneArm,
}

/// Bir varyasyonun standart kalıba göre geometrik farkları.
///
/// Ölçekler standart tutuş / duruşun katsayısıdır (1.0 = standart). Açılar
/// derece; uzunluklar form önizlemesinin figür birimindedir (ayakta boy
/// ≈ 0.9, omuz yarı genişliği 0.105).
class FormKinematics {
  const FormKinematics({
    this.gripWidthScale = 1.0,
    this.stanceWidthScale = 1.0,
    this.elbowFlareScale = 1.0,
    this.kneeFlareScale = 1.0,
    this.bodyPitchDeg = 0,
    this.platform = FormPlatform.none,
    this.leanOffset = 0,
    this.bodyAxisDeg,
    this.asymmetry = FormAsymmetry.none,
    this.hipFlexionDeg,
    this.hollowArc = false,
  });

  /// Standart kalıp (fark yok).
  static const standard = FormKinematics();

  /// Ön görünümde el yarı aralığı katsayısı (Geniş 1.6, Elmas 0.4).
  final double gripWidthScale;

  /// Ön görünümde ayak yarı aralığı katsayısı (Sumo 1.6).
  final double stanceWidthScale;

  /// Dirseğin gövdeden yana açılma katsayısı (Geniş > 1, Dar < 1).
  final double elbowFlareScale;

  /// Dizin dışa açılma katsayısı (Sumo > 1).
  final double kneeFlareScale;

  /// Yan görünümde gövde eğimi farkı: + baş yukarı (Incline), − ayaklar
  /// yukarı (Decline).
  final double bodyPitchDeg;

  /// Eğimde yükseltinin olduğu uç.
  final FormPlatform platform;

  /// Yan görünümde omuzun el bileğinin önüne kayması (figür birimi;
  /// 0 = standart kalıbın kendi yerleşimi).
  final double leanOffset;

  /// Dikey itişte gövde ekseninin yatayla açısı (Pike 65°, Amuda 90°).
  final double? bodyAxisDeg;

  /// Tek taraflı varyasyon.
  final FormAsymmetry asymmetry;

  /// Bacakların kalçadan öne açısı (L-Sit, Hanging Leg Raise: 90°).
  final double? hipFlexionDeg;

  /// Hollow body: bel yerde, gövde + bacaklar gergin yay.
  final bool hollowArc;

  /// Hollow yayında bacakların zeminle açısı.
  static const double hollowLegLiftDeg = 25;

  bool get isWideGrip => gripWidthScale > 1.2;
  bool get isNarrowGrip => gripWidthScale < 0.8;
  bool get isWideStance => stanceWidthScale > 1.2;
  bool get isStandard => this == standard;

  /// Hareketin adından / id'sinden kinematik farkları çıkarır.
  static FormKinematics of(Exercise exercise) =>
      resolve(id: exercise.id, name: exercise.name);

  /// [of] için ad tabanlı çözümleyici (id + ad birlikte taranır).
  static FormKinematics resolve({required String id, required String name}) {
    final key = ' ${normalizeFormKey('$id $name')} ';
    bool any(List<String> l) => l.any(key.contains);

    final isPush = any(['push up', 'pushup', 'sinav']);
    final isPull = any(['pull up', 'pullup', 'chin up', 'barfiks']);
    final lowerBody = any([
      'squat',
      'comel',
      'deadlift',
      'stance',
      'durus',
      'leg press',
    ]);

    var grip = 1.0;
    var stance = 1.0;
    var flare = 1.0;
    var knee = 1.0;
    var pitch = 0.0;
    var platform = FormPlatform.none;
    var lean = 0.0;
    double? axis;
    var asym = FormAsymmetry.none;
    double? hipFlex;
    var hollow = false;

    // Geniş tutuş / duruş
    if (any(['sumo'])) {
      stance = kWideScale;
      knee = kWideScale;
    } else if (any(['wide', 'genis'])) {
      if (lowerBody) {
        stance = kWideScale;
        knee = kWideScale;
      } else {
        grip = kWideScale;
        flare = kWideScale;
      }
    }

    // Dar / elmas tutuş
    if (any(['diamond', 'elmas'])) {
      grip = kDiamondScale;
      flare = kTuckedFlareScale;
    } else if (any(['close grip', 'narrow', ' dar '])) {
      grip = kCloseGripScale;
      flare = kTuckedFlareScale;
    }

    // Eğimli şınavlar (bench / dambıl incline varyasyonları hariç)
    if (isPush) {
      if (any(['incline', 'egimli'])) {
        pitch = kPitchDeg;
        platform = FormPlatform.hands;
      } else if (any(['decline'])) {
        pitch = -kDeclinePitchDeg;
        platform = FormPlatform.feet;
      }
    }

    // Öne omuz eğimi
    if (any(['pseudo planche', 'planche lean', 'planche push'])) {
      lean = kPlancheLean;
    } else if (any(['90 degree', '90 derece'])) {
      lean = kNinetyDegreeLean;
    }

    // Ters-V ve dikey itiş
    if (any(['handstand', 'amuda', 'hspu'])) {
      axis = kVerticalAxisDeg;
    } else if (any(['pike'])) {
      if (any(['elevated', 'yukseltilmis', 'box pike', 'feet elevated'])) {
        axis = kElevatedPikeAxisDeg;
        platform = FormPlatform.feet;
      } else {
        axis = kPikeAxisDeg;
      }
    }

    // Tek taraflı
    if (isPull && any(['one arm', 'tek kol', 'single arm'])) {
      asym = FormAsymmetry.oneArm;
    } else if (any(['archer', 'typewriter'])) {
      asym = FormAsymmetry.arm;
      grip = kArcherScale;
      flare = kWideScale;
    } else if (any([
      'single leg',
      'one leg',
      'tek bacak',
      'bulgarian',
      'split squat',
    ])) {
      asym = FormAsymmetry.leg;
    }

    // Kalça açılı çekiş / karın
    if (any([
      ' l sit ', // boşluklu: "wall sit" içinde eşleşmesin
      'hanging leg raise',
      'leg raise',
      'bacak kaldir',
      'toes to bar',
    ])) {
      hipFlex = kCoreHipFlexionDeg;
    } else if (any(['hollow'])) {
      hollow = true;
    }

    // Çekişte "wide" kalıbı (ör. Wide Grip Pull-up) zaten [grip] ile;
    // geniş tutuşlu çekişte dirsek açılması aynı katsayıyı izler.
    if (isPull && grip > 1.2) flare = kWideScale;

    return FormKinematics(
      gripWidthScale: grip,
      stanceWidthScale: stance,
      elbowFlareScale: flare,
      kneeFlareScale: knee,
      bodyPitchDeg: pitch,
      platform: platform,
      leanOffset: lean,
      bodyAxisDeg: axis,
      asymmetry: asym,
      hipFlexionDeg: hipFlex,
      hollowArc: hollow,
    );
  }

  /// Geniş tutuş / duruş katsayısı (standart genişliğin 1.6×'i).
  static const double kWideScale = 1.6;

  /// Archer / Typewriter: destek kolu yana düz uzanabilsin diye çok geniş.
  static const double kArcherScale = 1.8;

  /// Elmas tutuş: eller göğüs orta hattında.
  static const double kDiamondScale = 0.4;

  /// Dar (close-grip) tutuş.
  static const double kCloseGripScale = 0.55;

  /// Dar tutuşta dirsekler gövdeye bitişik.
  static const double kTuckedFlareScale = 0.3;

  /// Incline: gövde standarda göre baş yukarı eğimi.
  static const double kPitchDeg = 22;

  /// Decline: dipte gövde ayaklardan ellere ~20° eğimle iner.
  static const double kDeclinePitchDeg = 20;

  /// Pseudo planche: omuz bileğin ~0.16 birim (≈ 30 cm) önünde.
  static const double kPlancheLean = 0.16;

  /// 90° şınav: daha derin öne eğilme.
  static const double kNinetyDegreeLean = 0.18;

  static const double kPikeAxisDeg = 65;
  static const double kElevatedPikeAxisDeg = 78;
  static const double kVerticalAxisDeg = 90;
  static const double kCoreHipFlexionDeg = 90;

  @override
  bool operator ==(Object other) =>
      other is FormKinematics &&
      other.gripWidthScale == gripWidthScale &&
      other.stanceWidthScale == stanceWidthScale &&
      other.elbowFlareScale == elbowFlareScale &&
      other.kneeFlareScale == kneeFlareScale &&
      other.bodyPitchDeg == bodyPitchDeg &&
      other.platform == platform &&
      other.leanOffset == leanOffset &&
      other.bodyAxisDeg == bodyAxisDeg &&
      other.asymmetry == asymmetry &&
      other.hipFlexionDeg == hipFlexionDeg &&
      other.hollowArc == hollowArc;

  @override
  int get hashCode => Object.hash(
    gripWidthScale,
    stanceWidthScale,
    elbowFlareScale,
    kneeFlareScale,
    bodyPitchDeg,
    platform,
    leanOffset,
    bodyAxisDeg,
    asymmetry,
    hipFlexionDeg,
    hollowArc,
  );

  @override
  String toString() =>
      'FormKinematics(grip: $gripWidthScale, stance: $stanceWidthScale, '
      'flare: $elbowFlareScale, knee: $kneeFlareScale, '
      'pitch: $bodyPitchDeg, platform: ${platform.name}, '
      'lean: $leanOffset, axis: $bodyAxisDeg, asym: ${asymmetry.name}, '
      'hipFlex: $hipFlexionDeg, hollow: $hollowArc)';
}

/// Küçük harf, Türkçe karakter sadeleştirme, `_` / `-` → boşluk.
String normalizeFormKey(String s) => s
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('i̇', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[_\-]+'), ' ');

// ---------------------------------------------------------------------------
// Biyomekanik Form Farkı ipucu
// ---------------------------------------------------------------------------

/// Katalog hareketleri için elle yazılmış tek cümlelik form farkları.
const Map<String, String> _idCues = {
  // Kalistenik
  'standard_push_up':
      'Eller omuz hizasında, gövde düz bir çizgide; göğüs, ön omuz ve '
      'triseps yükü dengeli paylaşır.',
  'wide_push_up':
      'Eller omuz genişliğinin ~1.5× dışına yerleştirilir; göğüs dış '
      'liflerine binen moment kolu artar.',
  'diamond_push_up':
      'Eller göğüs orta hattında birleşir, dirsekler gövdeye yapışık kalır; '
      'yük triseps ve iç göğse kayar.',
  'incline_push_up':
      'Eller yükseltide, gövde ~22° baş yukarı; taşınan vücut ağırlığı '
      'oranı düşer, alt göğüs öne çıkar.',
  'decline_push_up':
      'Ayaklar yükseltide, gövde ~20° baş aşağı iner; yük üst göğüs ve ön '
      'omuza kayar.',
  'knee_push_up':
      'Dizler pivot olur; kaldıraç kısalır ve taşınan vücut ağırlığı '
      'oranı belirgin azalır.',
  'pike_push_up':
      'Kalça yukarıda ters-V (~65°); dipte baş ellerin hafif önüne iner, yük '
      'göğüsten ön omuza kayar.',
  'handstand_push_up':
      'Gövde tam dikey (90°); vücut ağırlığının tamamı omuz ve triseps '
      'üzerinden dikey itilir.',
  'pseudo_planche_push_up':
      'Omuzlar el bileklerinin belirgin önünde; ön omuz ve bilek üzerindeki '
      'moment kolu büyür.',
  '90_degree_push_up':
      'Omuzlar bileklerin çok önüne taşınır; dirsek 90°de gövde neredeyse '
      'yataya iner, ön omuz baskındır.',
  'dips_parallel_bar':
      'Gövde hafif öne eğik, dirsekler geriye bükülür; alt göğüs ve triseps '
      'tam vücut ağırlığı taşır.',
  'australian_row':
      'Gövde barın altında eğik bir plank; ayak konumu yataya yaklaştıkça '
      'taşınan yük artar.',
  'standard_pull_up':
      'Omuz genişliğinden biraz geniş üstten tutuş; dirsekler kaburgaya '
      'çekilir, kanatlar baskındır.',
  'chin_up':
      'Alttan dar tutuşta dirsekler önde kalır; pazu kısa kas boyunda daha '
      'çok yük alır.',
  'wide_grip_pull_up':
      'Eller omuz genişliğinin ~1.6× dışında; dirsekler yana açılır, '
      'kanatların dış lifleri öne çıkar.',
  'archer_pull_up':
      'Kollar sırayla çeker: çalışan kol bükülürken diğeri yana düz gerilir; '
      'yükün çoğu çeken kola biner.',
  'one_arm_pull_up':
      'Tek el barın ortasını kavrar, diğer kol serbesttir; gövde dönmesini '
      'karın ve oblikler frenler.',
  'towel_dead_hang':
      'Bar yerine havludan tutunmak kavrama ve önkol (flexor) kaslarına binen '
      'izometrik yükü maksimize eder.',
  'hammer_curl':
      'Avuçlar gövdeye bakar, dambıl çekiç gibi dik tutulur; yük brakiyoradiyal '
      've önkola kayar.',
  'rear_delt_fly':
      'Gövde kalçadan ~45° öne eğik, sırt düz; kollar dirsekler hafif bükülü '
      'omuz hizasında yanlara açılır.',
  'lateral_raise':
      'Kollar yanlardan omuz hizasına kalkar; dirsek hafif bükülü kalarak '
      'yan omuz yüklenir.',
  'muscle_up':
      'Çekişin sonunda bilekler bar üstüne döner; çekiş itişe geçerken '
      'göğüs barın üzerine taşınır.',
  'front_lever_raise':
      'Gövde düz bir kaldıraç gibi bardan yataya döner; kanatlar uzun '
      'moment koluna karşı çalışır.',
  'tuck_front_lever':
      'Dizler göğse toplanır, kaldıraç kısalır; kanatlar ve karın '
      'izometrik çalışır.',
  'l_sit_hold':
      'Bacaklar kalçadan ~90° önde düz tutulur; kalça fleksörleri ve '
      'karın izometrik yüklenir.',
  'hollow_body_hold':
      'Bel yere bastırılır, gövde ve bacaklar gergin bir yay oluşturur; '
      'ön karın zinciri izometrik yüklenir.',
  'bulgarian_split_squat':
      'Arka ayak yükseltide destek verir; yükün büyük kısmı ön bacağın '
      'quadriseps ve kalçasına biner.',
  'pistol_squat':
      'Tek bacak tam derinliğe iner, serbest bacak önde düz kalır; denge ve '
      'ayak bileği mobilitesi kritik.',
  'shrimp_squat':
      'Serbest bacak arkada bükülü tutulur; gövde öne eğilerek ön bacağın '
      'diz yükü artar.',
  'standard_squat':
      'Ayaklar omuz genişliğinde, kalça ve diz birlikte bükülür; gövde '
      'dik kalarak quadriseps baskındır.',
  'lunge':
      'Bacaklar sırayla öne alınır, iki diz ~90°ye iner; ön bacak yükün '
      'çoğunu taşır.',
  'nordic_curl':
      'Dizler sabit, gövde düz bir çizgide öne düşerken hamstring eksantrik '
      'olarak frenler.',
  'glute_bridge':
      'Omuzlar yerde, kalça diz–omuz çizgisine kadar itilir; kalça tam '
      'ekstansiyonda en çok yüklenir.',
  'wall_sit':
      'Sırt duvara yaslı, kalça ve diz ~90°de sabit; yükü quadriseps '
      'izometrik olarak taşır.',
  'wrist_curl': _wristCurlCue,
  'side_plank':
      'Dirsek omzun altında, gövde yana düz; alt taraftaki oblikler yerçekimine '
      'karşı çalışır.',
  'plank':
      'Önkollar ve ayak uçları arasında düz gövde; karın, kalçanın sarkmasını '
      'izometrik olarak engeller.',
  'tuck_planche':
      'Omuzlar bileklerin önünde, dizler göğüste; tüm ağırlık eller üzerinde '
      'dengelenir.',
  // Vücut geliştirme
  'barbell_bench_press':
      'Bar orta göğse iner, dirsekler gövdeye ~45–60°; göğüs, ön omuz ve '
      'triseps birlikte çalışır.',
  'incline_dumbbell_press':
      'Sehpa eğimi itiş vektörünü yukarı çevirir; yük üst göğüs ve ön '
      'omuza kayar.',
  'decline_bench_press':
      'Sehpa baş aşağı ~20° eğimli, bar alt göğse dik iner; alt göğüs '
      'lifleri öne çıkar.',
  'hanging_leg_raise':
      'Bacaklar kalçadan ~90° öne kaldırılır; kalça fleksörleri ve alt '
      'karın uzun kaldıraca karşı çalışır.',
  'back_squat':
      'Bar sırtta, gövde hafif öne eğik; kalça ve quadriseps birlikte '
      'yüklenir.',
  'front_squat': 'Bar önde, gövde daha dik; yük quadriseps ve üst sırta kayar.',
  'deadlift':
      'Bar bacaklara yakın, sırt nötr; kalça ve hamstring zinciri yükü '
      'yerden kaldırır.',
  'romanian_deadlift':
      'Dizler hafif bükülü sabit, kalça geriye menteşelenir; hamstring '
      'uzun kas boyunda yüklenir.',
  'lying_leg_curl':
      'Diz eklemi sabit eksen görevi görür; uyluk sehpada sabitken topuklar '
      'kalçaya çekilerek hamstring izole edilir.',
  'leg_extension':
      'Kalça sabitken yalnızca diz eklemi açılır; quadriceps kası tek '
      'eklemde izole olarak yüklenir.',
  'walking_lunge':
      'Her adımda öndeki ve arkadaki bacak yer değiştirir; dinamik '
      'tek-bacak denge ve kalça/quadriceps gücü birlikte çalışır.',
};

const _wristCurlCue =
    'Önkol sabit kalır, hareket yalnızca el bileğinden yapılır; bilek '
    'fleksörleri ve önkol izole olarak yüklenir.';

/// Hareket için tek cümlelik "Biyomekanik Form Farkı" ipucu.
///
/// Öncelik: katalog id'si → ad / varyasyon özellikleri (geniş, dar, eğimli,
/// öne eğilme, ters-V, tek taraflı, kalça açılı) → baskın kas bölgesi.
String biomechanicalFormCue(Exercise exercise) {
  final byId = _idCues[exercise.id];
  if (byId != null) return byId;

  final k = FormKinematics.of(exercise);
  final key = ' ${normalizeFormKey('${exercise.id} ${exercise.name}')} ';
  bool any(List<String> l) => l.any(key.contains);

  // Katalog dışı bilek curl adları (Barbell / Dumbbell Wrist Curl).
  if (any([' wrist curl ', ' bilek curl '])) return _wristCurlCue;

  if (k.asymmetry == FormAsymmetry.arm) {
    return 'Çalışan kol bükülürken destek kolu yana düz uzanır; yükün çoğu '
        'tek kola biner.';
  }
  if (k.asymmetry == FormAsymmetry.oneArm) {
    return 'Tek el barın ortasını kavrar, diğer kol serbesttir; tüm vücut '
        'ağırlığı tek kola biner.';
  }
  if (k.asymmetry == FormAsymmetry.leg) {
    return 'Yük tek bacakta toplanır; destek bacağı yalnızca dengeye yardım '
        'eder, kalça stabilizatörleri devreye girer.';
  }
  if (k.bodyAxisDeg == FormKinematics.kVerticalAxisDeg) {
    return 'Gövde tam dikey (90°); vücut ağırlığının tamamı omuz ve triseps '
        'üzerinden dikey itilir.';
  }
  if (k.bodyAxisDeg != null) {
    return 'Kalça yukarıda ters-V (~${k.bodyAxisDeg!.round()}°); itiş vektörü '
        'dikeye yaklaşır, yük ön omuza kayar.';
  }
  if (k.leanOffset > 0) {
    return 'Omuzlar el bileklerinin belirgin önünde; ön omuz ve bilek '
        'üzerindeki moment kolu büyür.';
  }
  if (k.bodyPitchDeg > 0) {
    return 'Eller yükseltide, gövde ~22° baş yukarı; taşınan vücut ağırlığı '
        'oranı düşer.';
  }
  if (k.bodyPitchDeg < 0) {
    return 'Ayaklar yükseltide, gövde ~20° baş aşağı iner; yük üst göğüs ve '
        'ön omuza kayar.';
  }
  if (k.isWideStance) {
    return 'Ayaklar omuz genişliğinin ~1.6× dışında, dizler dışa açılır; iç '
        'bacak (adduktor) ve kalça yükü artar.';
  }
  if (k.isWideGrip) {
    return any(['pull', 'chin', 'barfiks', 'row', 'pulldown'])
        ? 'Eller omuz genişliğinin ~1.6× dışında; dirsekler yana açılır, '
              'kanatların dış lifleri öne çıkar.'
        : 'Eller omuz genişliğinin ~1.5× dışına yerleştirilir; göğüs dış '
              'liflerine binen moment kolu artar.';
  }
  if (k.isNarrowGrip) {
    return 'Eller orta hatta yakın, dirsekler gövdeye bitişik; yük triseps '
        've iç göğse kayar.';
  }
  if (k.hipFlexionDeg != null) {
    return 'Bacaklar kalçadan ~90° önde tutulur; kalça fleksörleri ve karın '
        'izometrik çalışır.';
  }
  if (k.hollowArc) {
    return 'Bel yere bastırılır, gövde ve bacaklar gergin bir yay oluşturur; '
        'ön karın zinciri yüklenir.';
  }
  return _regionCue(exercise);
}

String _regionCue(Exercise exercise) {
  MuscleCompartment? top;
  if (exercise.compartmentWeights.isNotEmpty) {
    top = exercise.compartmentWeights.entries
        .reduce((a, b) => b.value > a.value ? b : a)
        .key;
  }
  switch (top) {
    case MuscleCompartment.upperChest:
    case MuscleCompartment.midChest:
    case MuscleCompartment.lowerChest:
      return 'Kollar gövdenin önünde kapanır; göğüs lifleri kol hattı boyunca '
          'kısalarak yükü taşır.';
    case MuscleCompartment.anteriorDeltoid:
    case MuscleCompartment.lateralDeltoid:
    case MuscleCompartment.posteriorDeltoid:
      return 'Kol omuz ekseninden uzaklaştıkça moment kolu büyür; yük en çok '
          'omuz hizasında hissedilir.';
    case MuscleCompartment.lats:
    case MuscleCompartment.upperBackTraps:
      return 'Dirsekler gövdeye doğru çekilir, kürek kemikleri birlikte '
          'kapanır; sırt kasları baskındır.';
    case MuscleCompartment.lowerBack:
    case MuscleCompartment.hamstrings:
    case MuscleCompartment.glutes:
      return 'Hareket kalçadan menteşelenir, sırt nötr kalır; arka zincir '
          'yükü taşır.';
    case MuscleCompartment.biceps:
    case MuscleCompartment.triceps:
    case MuscleCompartment.forearms:
      return 'Üst kol sabit kalır, hareket yalnızca dirsekten olur; yük tek '
          'eklemde izole edilir.';
    case MuscleCompartment.quads:
    case MuscleCompartment.calves:
      return 'Diz ve ayak bileği birlikte bükülür; ağırlık ayak ortasında '
          'kalarak bacak önü yüklenir.';
    case MuscleCompartment.core:
    case MuscleCompartment.obliques:
      return 'Gövde sabit tutulurken karın, kalça ve göğüs kafesi arasındaki '
          'mesafeyi kontrol eder.';
    case null:
      break;
  }
  final groups = exercise.targetMuscleGroups;
  if (groups.contains(MuscleGroup.core)) {
    return 'Gövde sabit tutulurken karın, kalça ve göğüs kafesi arasındaki '
        'mesafeyi kontrol eder.';
  }
  return 'Hareket boyunca gövde nötr, eklemler hizalı kalır; yük hedef kasta '
      'toplanır.';
}
