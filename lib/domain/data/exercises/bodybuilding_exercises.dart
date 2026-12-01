// lib/domain/data/exercises/bodybuilding_exercises.dart

import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';

/// Vücut geliştirme (serbest ağırlık / kablo / makine) hareketleri: 40 hareket.
///
/// * Değerler "Biyomekanik Yük ve Toparlanma Modeli" raporunun 80 hareketlik
///   veri setinden (41–80) birebir aktarılmıştır. MLI birleşik formülle
///   hesaplanır; dış yük `loadKg`, gövde kütle katılımı `bodyWeightRatio`
///   (izolasyon/makine 0.0, ör. Back Squat 0.88, Deadlift 0.65).
/// * Her egzersizin kompartıman ağırlıkları toplamı tam olarak 1.00'dır.
final Map<String, Exercise> bodybuildingExercises = {
  // 0° yatay bench press sternokostal ve orta göğüste homojen yüksek sEMG
  // üretir (Barnett et al., 1995; Lauver et al., 2016).
  'barbell_bench_press': Exercise(
    name: 'Barbell Bench Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.midChest: 0.40,
      MuscleCompartment.upperChest: 0.18,
      MuscleCompartment.triceps: 0.16,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.lowerChest: 0.12,
    },
  ),
  // 30° eğim klaviküler baş sEMG aktivasyonunu artırırken serbest dambıl
  // stabilizasyonu ön omuz katılımını yükseltir (Barnett et al., 1995; Lauver
  // et al., 2016).
  'incline_dumbbell_press': Exercise(
    name: 'Incline Dumbbell Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.upperChest: 0.42,
      MuscleCompartment.midChest: 0.22,
      MuscleCompartment.anteriorDeltoid: 0.20,
      MuscleCompartment.triceps: 0.16,
    },
  ),
  // Negatif eğim kostal/alt pektoral baş aktivasyonunu artırırken ön deltoid
  // katılımını düşürür (Lauver et al., 2016).
  'decline_bench_press': Exercise(
    name: 'Decline Bench Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.95,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lowerChest: 0.38,
      MuscleCompartment.midChest: 0.26,
      MuscleCompartment.triceps: 0.18,
      MuscleCompartment.anteriorDeltoid: 0.10,
      MuscleCompartment.upperChest: 0.08,
    },
  ),
  // Uzun kol yatay/aşağı adduksiyon moment kolu yüksek tork yaratır ve
  // alt/orta göğüs lif hizalanmasına uyar.
  'high_to_low_cable_fly': Exercise(
    name: 'High-to-Low Cable Fly',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.35,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lowerChest: 0.46,
      MuscleCompartment.midChest: 0.32,
      MuscleCompartment.upperChest: 0.08,
      MuscleCompartment.anteriorDeltoid: 0.08,
      MuscleCompartment.biceps: 0.06,
    },
  ),
  // Aşağıdan yukarı omuz fleksiyonu + adduksiyon klaviküler pektoral ve ön
  // omuz liflerini direkt izole eder.
  'low_to_high_cable_fly': Exercise(
    name: 'Low-to-High Cable Fly',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.35,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.upperChest: 0.54,
      MuscleCompartment.midChest: 0.22,
      MuscleCompartment.anteriorDeltoid: 0.18,
      MuscleCompartment.biceps: 0.06,
    },
  ),
  // Sabit hat stabilizasyon ihtiyacını azaltır; büyük kas gruplarına odaklı
  // stabil itiş sağlar ancak serbest barbele kıyasla sinerjist talebi daha
  // düşüktür.
  'machine_chest_press': Exercise(
    name: 'Machine Chest Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.90,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.midChest: 0.42,
      MuscleCompartment.upperChest: 0.16,
      MuscleCompartment.triceps: 0.16,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.lowerChest: 0.12,
    },
  ),
  // Ayakta dikey pres ön omuz ve trisepsi domine ederken kor ve üst trapez
  // stabilizasyonunu yüksek tutar (Saeterbakken & Fimland, 2013).
  'overhead_press': Exercise(
    name: 'Overhead Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.42,
      MuscleCompartment.triceps: 0.18,
      MuscleCompartment.upperBackTraps: 0.12,
      MuscleCompartment.lateralDeltoid: 0.12,
      MuscleCompartment.upperChest: 0.08,
      MuscleCompartment.lowerBack: 0.04,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Sırt destekli dambıl presi kor yorgunluğunu azaltarak ön ve yan deltoid
  // izole çıktısını artırır (Saeterbakken & Fimland, 2013).
  'seated_dumbbell_shoulder_press': Exercise(
    name: 'Seated Dumbbell Shoulder Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.46,
      MuscleCompartment.lateralDeltoid: 0.16,
      MuscleCompartment.triceps: 0.16,
      MuscleCompartment.upperBackTraps: 0.10,
      MuscleCompartment.upperChest: 0.08,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Tam uzanmış kol ~70-80 cm moment kolu ile küçük ağırlıkta büyük
  // glenohumeral tork üretir; lateral deltoidi domine eder (Coratella et al.,
  // 2020).
  'lateral_raise': Exercise(
    name: 'Lateral Raise',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.50,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lateralDeltoid: 0.72,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.anteriorDeltoid: 0.10,
      MuscleCompartment.posteriorDeltoid: 0.04,
    },
  ),
  // Yatay abdüksiyon uzun moment koluyla posterior deltoid ve orta trapezi
  // hedefler (Boeckh-Behrens & Buskies, 2000).
  'rear_delt_fly': Exercise(
    name: 'Rear Delt Fly',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.50,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.posteriorDeltoid: 0.66,
      MuscleCompartment.upperBackTraps: 0.22,
      MuscleCompartment.lateralDeltoid: 0.08,
      MuscleCompartment.lowerBack: 0.04,
    },
  ),
  // Yüksek dirsekli yatay abdüksiyon + eksternal rotasyon arka omuz ve
  // orta/alt trapezi yüksek oranda uyarır.
  'face_pull': Exercise(
    name: 'Face Pull',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.posteriorDeltoid: 0.50,
      MuscleCompartment.upperBackTraps: 0.28,
      MuscleCompartment.lateralDeltoid: 0.08,
      MuscleCompartment.biceps: 0.08,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Orta-geniş tutuşta omuz abdüksiyonu lateral deltoid ve üst trapez
  // aktivasyonunu birlikte yükseltir.
  'upright_row': Exercise(
    name: 'Upright Row',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.10,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lateralDeltoid: 0.38,
      MuscleCompartment.upperBackTraps: 0.30,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.biceps: 0.10,
      MuscleCompartment.forearms: 0.08,
    },
  ),
  // Maksimal sistemik yük; erektör spina, kalça, hamstring ve trapez/ön kolu
  // eşzamanlı yükler (Escamilla et al., 2002).
  'deadlift': Exercise(
    name: 'Deadlift',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.65,
    compartments: {
      MuscleCompartment.lowerBack: 0.24,
      MuscleCompartment.hamstrings: 0.16,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.quads: 0.14,
      MuscleCompartment.glutes: 0.14,
      MuscleCompartment.lats: 0.10,
      MuscleCompartment.forearms: 0.08,
    },
  ),
  // Öne eğik gövdede hem lats hem skapular retraktörler hem de izometrik bel
  // stabilizatörleri yüksek aktivasyon gösterir (Lehman et al., 2004).
  'barbell_row': Exercise(
    name: 'Barbell Row',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.35,
    compartments: {
      MuscleCompartment.lats: 0.32,
      MuscleCompartment.upperBackTraps: 0.28,
      MuscleCompartment.lowerBack: 0.12,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.biceps: 0.10,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Öne çekiş (pronasyon, orta-geniş tutuş) omuz adduksiyonuyla lats
  // aktivasyonunu maksimize eder (Andersen et al., 2014; Signorile et al.,
  // 2002).
  'lat_pulldown': Exercise(
    name: 'Lat Pulldown',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.95,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lats: 0.46,
      MuscleCompartment.biceps: 0.18,
      MuscleCompartment.upperBackTraps: 0.16,
      MuscleCompartment.posteriorDeltoid: 0.10,
      MuscleCompartment.forearms: 0.10,
    },
  ),
  // Nötr/dar tutuşlu yatay çekişte orta trapez/romboidler ve alt lats eşit
  // ağırlıkta çalışır (Lehman et al., 2004).
  'seated_cable_row': Exercise(
    name: 'Seated Cable Row',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.95,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lats: 0.32,
      MuscleCompartment.upperBackTraps: 0.30,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.biceps: 0.12,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.lowerBack: 0.06,
    },
  ),
  // Tek kol destekli çekiş ROM'u artırır; dirsek kalçaya çekildiğinde lats ve
  // teres major vurgusu öne çıkar.
  'single_arm_dumbbell_row': Exercise(
    name: 'Single-Arm Dumbbell Row',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.lats: 0.40,
      MuscleCompartment.upperBackTraps: 0.22,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.biceps: 0.12,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.lowerBack: 0.06,
    },
  ),
  // Kısa skapular elevasyon hattı yüksek harici yükle üst trapez ve kavrama
  // kaslarını izole eder.
  'barbell_shrug': Exercise(
    name: 'Barbell Shrug',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.90,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.upperBackTraps: 0.78,
      MuscleCompartment.forearms: 0.16,
      MuscleCompartment.posteriorDeltoid: 0.06,
    },
  ),
  // 45° gövde ekstansiyonunda erektör spina, gluteus maksimus ve hamstringler
  // posterior zinciri paylaşır (Bourne et al., 2017).
  'back_extension': Exercise(
    name: 'Back Extension',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.95,
    bodyWeightRatio: 0.45,
    compartments: {
      MuscleCompartment.lowerBack: 0.44,
      MuscleCompartment.glutes: 0.30,
      MuscleCompartment.hamstrings: 0.26,
    },
  ),
  // Supine dirsek fleksiyonu biseps brakiide en yüksek mekanik moment ve sEMG
  // üretir (Marcolin et al., 2018).
  'barbell_curl': Exercise(
    name: 'Barbell Curl',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.biceps: 0.76,
      MuscleCompartment.forearms: 0.18,
      MuscleCompartment.anteriorDeltoid: 0.06,
    },
  ),
  // Nötr ön kol pozisyonu brakioradialis ve brakialis aktivasyonunu anlamlı
  // artırır (Marcolin et al., 2018).
  'hammer_curl': Exercise(
    name: 'Hammer Curl',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.biceps: 0.56,
      MuscleCompartment.forearms: 0.40,
      MuscleCompartment.anteriorDeltoid: 0.04,
    },
  ),
  // Omuz ekstansiyonunda yapılan curl biseps uzun başını uzun sarkomer boyunda
  // yükler (Marcolin et al., 2018 curl mekaniği).
  'incline_dumbbell_curl': Exercise(
    name: 'Incline Dumbbell Curl',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.25,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.biceps: 0.78,
      MuscleCompartment.forearms: 0.14,
      MuscleCompartment.anteriorDeltoid: 0.08,
    },
  ),
  // Nötr omuz açısında dirsek ekstansiyonu lateral ve medial triseps başlarını
  // yüksek oranda uyarır (Maeo et al., 2023).
  'triceps_pushdown': Exercise(
    name: 'Triceps Pushdown',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.triceps: 0.86,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.core: 0.06,
    },
  ),
  // 90° omuz fleksiyonunda yapılan ekstansiyon üç başı ve özellikle uzun baş
  // gerilimini dengeler.
  'skull_crusher': Exercise(
    name: 'Skull Crusher',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.triceps: 0.86,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.anteriorDeltoid: 0.06,
    },
  ),
  // 180° omuz elevasyonu uzun başta tam gerilme sağlayarak nötr kola göre
  // ~1.4x daha fazla hipertrofi üretir (Maeo et al., 2023).
  'overhead_triceps_extension': Exercise(
    name: 'Overhead Triceps Extension',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.20,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.triceps: 0.88,
      MuscleCompartment.anteriorDeltoid: 0.06,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Saf el bileği fleksiyonu ön kol fleksör kas grubunu izole şekilde yükler.
  'wrist_curl': Exercise(
    name: 'Wrist Curl',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.10,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.forearms: 0.94,
      MuscleCompartment.biceps: 0.06,
    },
  ),
  // High-bar/paralel çömelme vastus lateralis/medialis ve gluteus maksimusu
  // yüksek yükle çalıştırır (Contreras et al., 2015; Escamilla et al., 2001).
  'back_squat': Exercise(
    name: 'Back Squat',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.88,
    compartments: {
      MuscleCompartment.quads: 0.44,
      MuscleCompartment.glutes: 0.28,
      MuscleCompartment.lowerBack: 0.12,
      MuscleCompartment.hamstrings: 0.08,
      MuscleCompartment.calves: 0.04,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Önde taşınan bar gövdeyi dikleştirir, diz ekstansiyon momentini ve
  // quadriceps sEMG'sini artırır (Yavuz et al., 2015).
  'front_squat': Exercise(
    name: 'Front Squat',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.88,
    compartments: {
      MuscleCompartment.quads: 0.52,
      MuscleCompartment.glutes: 0.20,
      MuscleCompartment.upperBackTraps: 0.08,
      MuscleCompartment.lowerBack: 0.08,
      MuscleCompartment.hamstrings: 0.06,
      MuscleCompartment.core: 0.06,
    },
  ),
  // 45° kızak eğimi efektif yerçekimi bileşenini sin(45°)≈0.71'e düşürür ve
  // aksiyal bel yükünü ortadan kaldırır (Escamilla et al., 2001).
  'leg_press': Exercise(
    name: 'Leg Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.65,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.quads: 0.60,
      MuscleCompartment.glutes: 0.26,
      MuscleCompartment.hamstrings: 0.08,
      MuscleCompartment.calves: 0.06,
    },
  ),
  // Diz fleksiyonu sınırlı kalça menteşesi hamstringleri uzun sarkomer boyunda
  // yüksek gerilimle yükler (Bourne et al., 2017).
  'romanian_deadlift': Exercise(
    name: 'Romanian Deadlift',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.65,
    compartments: {
      MuscleCompartment.hamstrings: 0.36,
      MuscleCompartment.glutes: 0.22,
      MuscleCompartment.lowerBack: 0.20,
      MuscleCompartment.upperBackTraps: 0.10,
      MuscleCompartment.lats: 0.06,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Tam kalça ekstansiyonunda yatay kuvvet vektörü back squata kıyasla anlamlı
  // derecede yüksek gluteus sEMG üretir (Contreras et al., 2015).
  'hip_thrust': Exercise(
    name: 'Hip Thrust',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.40,
    compartments: {
      MuscleCompartment.glutes: 0.68,
      MuscleCompartment.hamstrings: 0.18,
      MuscleCompartment.quads: 0.08,
      MuscleCompartment.lowerBack: 0.06,
    },
  ),
  // İzole diz fleksiyonu hamstringlerin distal ve medial bölgelerini yüksek
  // sEMG ile uyarır.
  'lying_leg_curl': Exercise(
    name: 'Lying Leg Curl',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.hamstrings: 0.86,
      MuscleCompartment.calves: 0.10,
      MuscleCompartment.glutes: 0.04,
    },
  ),
  // Açık kinetik zincir diz ekstansiyonu rektus femoris dahil tüm quadriceps
  // başlarını maksimum izole eder.
  'leg_extension': Exercise(
    name: 'Leg Extension',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.quads: 0.96,
      MuscleCompartment.glutes: 0.04,
    },
  ),
  // Diz ekstansiyonunda gastroknemius tam boydadır ve oturarak varyasyona göre
  // daha fazla hipertrofi sağlar (Kinoshita et al., 2023).
  'standing_calf_raise': Exercise(
    name: 'Standing Calf Raise',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.00,
    bodyWeightRatio: 0.88,
    compartments: {
      MuscleCompartment.calves: 0.94,
      MuscleCompartment.quads: 0.06,
    },
  ),
  // 90° diz fleksiyonu gastroknemiusu mekanik olarak gevşetir ve kuvvet
  // üretimini soleusa yönlendirir (Kinoshita et al., 2023).
  'seated_calf_raise': Exercise(
    name: 'Seated Calf Raise',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.85,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.calves: 0.96,
      MuscleCompartment.hamstrings: 0.04,
    },
  ),
  // İleri ivmeli tek bacak adım döngüsü hem kalça hem quadriceps üzerinde
  // dinamik stabilizasyon yükü oluşturur.
  'walking_lunge': Exercise(
    name: 'Walking Lunge',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.12,
    bodyWeightRatio: 0.90,
    compartments: {
      MuscleCompartment.quads: 0.42,
      MuscleCompartment.glutes: 0.36,
      MuscleCompartment.hamstrings: 0.10,
      MuscleCompartment.forearms: 0.04,
      MuscleCompartment.calves: 0.04,
      MuscleCompartment.obliques: 0.04,
    },
  ),
  // Yüklü omurga fleksiyonu rektus abdominis için ilerlemeli mekanik gerilim
  // sağlar (Escamilla et al., 2010).
  'cable_crunch': Exercise(
    name: 'Cable Crunch',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.05,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.core: 0.78,
      MuscleCompartment.obliques: 0.22,
    },
  ),
  // Posterior pelvik tilt sırasında asılı kalça fleksiyonu rektus abdominis ve
  // obliklerde en yüksek EMG genliklerinden birini verir.
  'hanging_leg_raise': Exercise(
    name: 'Hanging Leg Raise',
    type: ExerciseType.bodybuilding,
    leverageFactor: 0.95,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.core: 0.54,
      MuscleCompartment.obliques: 0.16,
      MuscleCompartment.forearms: 0.12,
      MuscleCompartment.quads: 0.10,
      MuscleCompartment.lats: 0.08,
    },
  ),
  // Uzayan kaldıraç koluna karşı anti-ekstansiyon sEMG çalışmalarında rektus
  // abdominis ve obliklerde zirve aktivasyon gösterir (Escamilla et al.,
  // 2010).
  'ab_wheel_rollout': Exercise(
    name: 'Ab Wheel Rollout',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.15,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.core: 0.54,
      MuscleCompartment.obliques: 0.20,
      MuscleCompartment.lats: 0.10,
      MuscleCompartment.anteriorDeltoid: 0.10,
      MuscleCompartment.triceps: 0.06,
    },
  ),
  // Yanal kablo çekişine karşı anti-rotasyon torku eksternal ve internal
  // oblikleri yüksek izometrik gerilimle yükler.
  'pallof_press': Exercise(
    name: 'Pallof Press',
    type: ExerciseType.bodybuilding,
    leverageFactor: 1.30,
    bodyWeightRatio: 0.00,
    compartments: {
      MuscleCompartment.obliques: 0.64,
      MuscleCompartment.core: 0.24,
      MuscleCompartment.anteriorDeltoid: 0.08,
      MuscleCompartment.glutes: 0.04,
    },
  ),
};
