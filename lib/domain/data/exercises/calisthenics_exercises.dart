// lib/domain/data/exercises/calisthenics_exercises.dart

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/mli_models.dart';

/// Kalistenik (vücut ağırlığı) hareketleri: 40 hareket.
///
/// * Değerler "Biyomekanik Yük ve Toparlanma Modeli" raporunun 80 hareketlik
///   veri setinden (1–40) birebir aktarılmıştır: `leverageFactor` (Lf),
///   `bodyWeightRatio` (α_BW), `isIsometric`, `isoRefSec` (κ_iso) ve 18 alt
///   kompartıman ağırlıkları (toplam tam 1.00). Yorumlar raporun gerekçesidir.
/// * Anahtarlar (egzersiz id'leri) kalıcı veride kullanıldığı için DEĞİŞTİRİLMEZ.
/// * İlk 38 hareket `exerciseDatabase` çekirdeğidir; Faz 7 ekleri
///   (`towel_dead_hang`, `arch_body_hold`) listenin sonundadır.
final Map<String, Exercise> calisthenicsExercises = {
  // Elleri ~60 cm yükseltmek el reaksiyon kuvvetini ~%41-55 BW'ye düşürür
  // (Ebben et al., 2011) ve alt/orta göğüs vektörünü artırır.
  'incline_push_up': Exercise(
    name: 'Incline Push-up',
    leverageFactor: 0.45,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.midChest: 0.28,
      MuscleCompartment.lowerChest: 0.18,
      MuscleCompartment.triceps: 0.18,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.upperChest: 0.12,
      MuscleCompartment.core: 0.07,
      MuscleCompartment.obliques: 0.03,
    },
  ),
  // Dizler üzerinde kaldıraç kısalır; desteklenen yük üstte %53.6, altta %61.8
  // BW'dir (Suprak et al., 2011).
  'knee_push_up': Exercise(
    name: 'Knee Push-up',
    leverageFactor: 0.54,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.midChest: 0.34,
      MuscleCompartment.triceps: 0.19,
      MuscleCompartment.anteriorDeltoid: 0.15,
      MuscleCompartment.upperChest: 0.12,
      MuscleCompartment.lowerChest: 0.12,
      MuscleCompartment.core: 0.05,
      MuscleCompartment.obliques: 0.03,
    },
  ),
  // Ayak ucunda %69-75 BW yüklenir (Suprak et al., 2011); EMG aktivasyonu
  // eşdeğer yüklü bench press ile benzerdir (Calatayud et al., 2015).
  'standard_push_up': Exercise(
    name: 'Standard Push-up',
    leverageFactor: 0.69,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.midChest: 0.38,
      MuscleCompartment.triceps: 0.16,
      MuscleCompartment.upperChest: 0.14,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.lowerChest: 0.10,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Geniş el açıklığı yatay adduksiyon moment kolunu korurken triseps dirsek
  // ekstansiyon katkısını azaltır, pektoral payını artırır (Cogley et al.,
  // 2005).
  'wide_push_up': Exercise(
    name: 'Wide Push-up',
    leverageFactor: 0.68,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.midChest: 0.44,
      MuscleCompartment.anteriorDeltoid: 0.15,
      MuscleCompartment.upperChest: 0.14,
      MuscleCompartment.lowerChest: 0.10,
      MuscleCompartment.triceps: 0.10,
      MuscleCompartment.core: 0.05,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Dar taban dirsek fleksiyon torkunu yükselterek triseps brachii sEMG
  // aktivasyonunu anlamlı artırır (Cogley et al., 2005).
  'diamond_push_up': Exercise(
    name: 'Diamond Push-up',
    leverageFactor: 0.72,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.triceps: 0.34,
      MuscleCompartment.midChest: 0.24,
      MuscleCompartment.upperChest: 0.14,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.lowerChest: 0.06,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Ayakların yükseltilmesi ellerdeki dikey yükü %70-74 BW'ye çıkarır (Ebben
  // et al., 2011) ve klaviküler baş ile ön omuz payını artırır.
  'decline_push_up': Exercise(
    name: 'Decline Push-up',
    leverageFactor: 0.74,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.midChest: 0.28,
      MuscleCompartment.upperChest: 0.26,
      MuscleCompartment.anteriorDeltoid: 0.18,
      MuscleCompartment.triceps: 0.14,
      MuscleCompartment.lowerChest: 0.06,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Kalça fleksiyonu gövdeyi dikey itişe yaklaştırır; yük ön/yan omuz ve üst
  // trapeze kayar (Barnett et al., 1995 açı prensibi).
  'pike_push_up': Exercise(
    name: 'Pike Push-up',
    leverageFactor: 0.85,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.34,
      MuscleCompartment.triceps: 0.20,
      MuscleCompartment.upperChest: 0.14,
      MuscleCompartment.upperBackTraps: 0.10,
      MuscleCompartment.lateralDeltoid: 0.10,
      MuscleCompartment.midChest: 0.06,
      MuscleCompartment.core: 0.06,
    },
  ),
  // Tam %100 BW kapalı kinetik zincirde omuz hiperekstansiyonu/adduksiyonu alt
  // göğüs ve trisepsi yüksek oranda uyarır (Boeckh-Behrens & Buskies, 2000).
  'dips_parallel_bar': Exercise(
    name: 'Parallel Bar Dips',
    leverageFactor: 1.00,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lowerChest: 0.34,
      MuscleCompartment.triceps: 0.26,
      MuscleCompartment.midChest: 0.16,
      MuscleCompartment.anteriorDeltoid: 0.14,
      MuscleCompartment.upperChest: 0.06,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Ellerin kalçaya çekilip omuzların öne eğilmesi glenohumeral fleksiyon
  // moment kolunu uzatarak ön omuz torkunu dramatik artırır.
  'pseudo_planche_push_up': Exercise(
    name: 'Pseudo Planche Push-up',
    leverageFactor: 1.15,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.32,
      MuscleCompartment.midChest: 0.20,
      MuscleCompartment.upperChest: 0.16,
      MuscleCompartment.triceps: 0.14,
      MuscleCompartment.lowerChest: 0.06,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.forearms: 0.04,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Tam %100 BW dikey baş üstü itiş; yüksek stabilizasyon gereksinimiyle
  // ön/yan deltoid, üst trapez ve trisepsi domine eder.
  'handstand_push_up': Exercise(
    name: 'Handstand Push-up',
    leverageFactor: 1.25,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.36,
      MuscleCompartment.triceps: 0.24,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.lateralDeltoid: 0.12,
      MuscleCompartment.upperChest: 0.08,
      MuscleCompartment.core: 0.04,
      MuscleCompartment.lowerBack: 0.02,
    },
  ),
  // Amuttan bent-arm planche geçişi en uzun yatay moment koluyla aşırı ön
  // omuz, kor ve triseps kuvveti gerektirir.
  '90_degree_push_up': Exercise(
    name: '90 Degree Push-up',
    leverageFactor: 1.45,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.36,
      MuscleCompartment.triceps: 0.16,
      MuscleCompartment.upperChest: 0.12,
      MuscleCompartment.midChest: 0.10,
      MuscleCompartment.upperBackTraps: 0.08,
      MuscleCompartment.lateralDeltoid: 0.08,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.lowerBack: 0.04,
    },
  ),
  // Yatay çekiş mekaniği (%55-65 BW) skapular retraktörleri (orta
  // trapez/romboid) ve arka omuzu dikey çekişe göre daha çok çalıştırır
  // (Lehman et al., 2004).
  'australian_row': Exercise(
    name: 'Australian Row (Horizontal Pull)',
    leverageFactor: 0.60,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.upperBackTraps: 0.30,
      MuscleCompartment.lats: 0.26,
      MuscleCompartment.posteriorDeltoid: 0.16,
      MuscleCompartment.biceps: 0.16,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.lowerBack: 0.04,
    },
  ),
  // Supine tutuş tepe izometrikte biseps brachii moment kolu ve EMG genliği
  // maksimale yaklaşır (Youdas et al., 2010).
  'chin_up_hold_top': Exercise(
    name: 'Chin-up Hold Top',
    leverageFactor: 1.00,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.00,
    compartments: {
      MuscleCompartment.biceps: 0.32,
      MuscleCompartment.lats: 0.30,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.forearms: 0.10,
      MuscleCompartment.posteriorDeltoid: 0.08,
      MuscleCompartment.core: 0.06,
    },
  ),
  // Pronasyonlu tutuş bisepsin mekanik avantajını azaltıp brakioradialis/ön
  // kol ve alt trapez/lats izometrik yükünü artırır (Youdas et al., 2010).
  'pull_up_hold_top': Exercise(
    name: 'Pull-up Hold Top',
    leverageFactor: 1.00,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.00,
    compartments: {
      MuscleCompartment.lats: 0.36,
      MuscleCompartment.upperBackTraps: 0.20,
      MuscleCompartment.biceps: 0.18,
      MuscleCompartment.forearms: 0.12,
      MuscleCompartment.posteriorDeltoid: 0.10,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Tam %100 BW dikey pronasyon çekişi; lats %117-130 MVIC ve alt
  // trapez/biseps yüksek aktivasyon gösterir (Youdas et al., 2010).
  'standard_pull_up': Exercise(
    name: 'Standard Pull-up',
    leverageFactor: 1.00,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.42,
      MuscleCompartment.upperBackTraps: 0.18,
      MuscleCompartment.biceps: 0.16,
      MuscleCompartment.posteriorDeltoid: 0.10,
      MuscleCompartment.forearms: 0.10,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Supine tutuş biseps ve pektoralis majör alt/sternal katılımını artırırken
  // lats baskınlığını korur (Youdas et al., 2010).
  'chin_up': Exercise(
    name: 'Chin-up',
    leverageFactor: 0.96,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.36,
      MuscleCompartment.biceps: 0.26,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.posteriorDeltoid: 0.06,
      MuscleCompartment.core: 0.06,
      MuscleCompartment.lowerChest: 0.04,
    },
  ),
  // Geniş tutuş dirsek fleksiyon ROM'unu ve biseps payını azaltıp omuz
  // adduksiyonu üzerinden lats/teres major oranını yükseltir (Andersen et al.,
  // 2014).
  'wide_grip_pull_up': Exercise(
    name: 'Wide Grip Pull-up',
    leverageFactor: 1.08,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.46,
      MuscleCompartment.upperBackTraps: 0.20,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.biceps: 0.10,
      MuscleCompartment.forearms: 0.08,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Asimetrik ağırlık aktarımı çalışan kola ~%70-80 BW yük bindirir ve anti-
  // rotasyon için oblik stabilizasyon gerektirir.
  'archer_pull_up': Exercise(
    name: 'Archer Pull-up',
    leverageFactor: 1.25,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.40,
      MuscleCompartment.biceps: 0.18,
      MuscleCompartment.upperBackTraps: 0.16,
      MuscleCompartment.posteriorDeltoid: 0.10,
      MuscleCompartment.forearms: 0.10,
      MuscleCompartment.obliques: 0.06,
    },
  ),
  // Dizler göğse çekili yatay asılışta CoM omuza yakınlaşır; düz kol omuz
  // ekstansiyonunda lats, arka omuz ve triseps uzun başı izometrik çalışır.
  'tuck_front_lever': Exercise(
    name: 'Tuck Front Lever',
    leverageFactor: 0.90,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 2.50,
    compartments: {
      MuscleCompartment.lats: 0.42,
      MuscleCompartment.upperBackTraps: 0.18,
      MuscleCompartment.core: 0.14,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.triceps: 0.08,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Gövde düz iken omuz ekstansiyon torku T = BW * d_CoM * cos(theta) ile tepe
  // noktasına ulaşır; lats ve kor yükü Tuck'tan ~%55 daha yüksektir.
  'front_lever_raise': Exercise(
    name: 'Front Lever Raise',
    leverageFactor: 1.40,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.40,
      MuscleCompartment.upperBackTraps: 0.16,
      MuscleCompartment.core: 0.16,
      MuscleCompartment.posteriorDeltoid: 0.12,
      MuscleCompartment.triceps: 0.08,
      MuscleCompartment.forearms: 0.06,
      MuscleCompartment.obliques: 0.02,
    },
  ),
  // Patlayıcı çekiş (lats, biseps, ön kol) ve geçiş/dip fazlarını (alt göğüs,
  // triseps, ön omuz) tek harekette birleştirir (Walker et al., 2023).
  'muscle_up': Exercise(
    name: 'Muscle-up',
    leverageFactor: 1.35,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.28,
      MuscleCompartment.lowerChest: 0.12,
      MuscleCompartment.upperBackTraps: 0.12,
      MuscleCompartment.biceps: 0.10,
      MuscleCompartment.triceps: 0.10,
      MuscleCompartment.midChest: 0.08,
      MuscleCompartment.anteriorDeltoid: 0.08,
      MuscleCompartment.posteriorDeltoid: 0.06,
      MuscleCompartment.forearms: 0.06,
    },
  ),
  // Tek kol üzerinde tam %100 BW çekişi eklem başına kuvvet talebini ~2 katına
  // çıkarır; maksimum lats, biseps ve kavrama gerektirir.
  'one_arm_pull_up': Exercise(
    name: 'One Arm Pull-up',
    leverageFactor: 1.65,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.lats: 0.40,
      MuscleCompartment.biceps: 0.20,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.forearms: 0.12,
      MuscleCompartment.posteriorDeltoid: 0.08,
      MuscleCompartment.obliques: 0.06,
    },
  ),
  // 90° diz fleksiyonunda izometrik diz ekstansiyon momenti doğrudan
  // quadricepse biner (Oranchuk et al., 2019).
  'wall_sit': Exercise(
    name: 'Wall Sit',
    leverageFactor: 0.70,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 4.00,
    compartments: {
      MuscleCompartment.quads: 0.72,
      MuscleCompartment.glutes: 0.16,
      MuscleCompartment.hamstrings: 0.06,
      MuscleCompartment.calves: 0.06,
    },
  ),
  // Tam kalça ekstansiyonunda gluteus maksimus kısalmış pozisyonda yüksek sEMG
  // verir (Contreras et al., 2015).
  'glute_bridge': Exercise(
    name: 'Glute Bridge',
    leverageFactor: 0.55,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.glutes: 0.62,
      MuscleCompartment.hamstrings: 0.24,
      MuscleCompartment.lowerBack: 0.10,
      MuscleCompartment.quads: 0.04,
    },
  ),
  // Ayakta düz diz plantar fleksiyonu gastroknemius ve soleusu %100 BW ile
  // yükler (Kinoshita et al., 2023).
  'calf_raise': Exercise(
    name: 'Calf Raise',
    leverageFactor: 0.90,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.calves: 0.94,
      MuscleCompartment.quads: 0.06,
    },
  ),
  // Vücut ağırlıklı çömelme bacak ve üst gövde kütlesini (~%88 BW) kullanarak
  // quadriceps ve kalçayı aktive eder (Escamilla et al., 2001).
  'standard_squat': Exercise(
    name: 'Standard Squat',
    leverageFactor: 0.88,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.48,
      MuscleCompartment.glutes: 0.30,
      MuscleCompartment.hamstrings: 0.08,
      MuscleCompartment.calves: 0.06,
      MuscleCompartment.lowerBack: 0.04,
      MuscleCompartment.core: 0.04,
    },
  ),
  // Bölünmüş duruş ön bacakta %65-75 BW taşıyarak kalça ve quadriceps talebini
  // çift bacağa göre artırır.
  'lunge': Exercise(
    name: 'Lunge',
    leverageFactor: 1.02,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.44,
      MuscleCompartment.glutes: 0.36,
      MuscleCompartment.hamstrings: 0.10,
      MuscleCompartment.calves: 0.06,
      MuscleCompartment.obliques: 0.04,
    },
  ),
  // Arka ayak yükseltildiğinde ön bacak yükün ~%85'ini taşır ve kalça
  // fleksiyon derinliği gluteal payı artırır (McCurdy et al., 2010).
  'bulgarian_split_squat': Exercise(
    name: 'Bulgarian Split Squat',
    leverageFactor: 1.15,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.42,
      MuscleCompartment.glutes: 0.40,
      MuscleCompartment.hamstrings: 0.08,
      MuscleCompartment.calves: 0.06,
      MuscleCompartment.obliques: 0.04,
    },
  ),
  // Pliometrik üçlü ekstansiyon yüksek hızda kuvvet üretimiyle baldır,
  // quadriceps ve kalçayı senkronize çalıştırır.
  'box_jump': Exercise(
    name: 'Box Jump',
    leverageFactor: 1.10,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.38,
      MuscleCompartment.glutes: 0.32,
      MuscleCompartment.calves: 0.18,
      MuscleCompartment.hamstrings: 0.12,
    },
  ),
  // Uzun kaldıraçlı eksantrik diz fleksiyonu hamstring (özellikle
  // semitendinosus/biceps femoris) üzerinde en yüksek sEMG'yi üretir (Bourne
  // et al., 2017).
  'nordic_curl': Exercise(
    name: 'Nordic Hamstring Curl',
    leverageFactor: 1.45,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.hamstrings: 0.74,
      MuscleCompartment.glutes: 0.12,
      MuscleCompartment.calves: 0.08,
      MuscleCompartment.lowerBack: 0.06,
    },
  ),
  // Arka bacak tutulduğundan dik gövde ve büyük diz fleksiyon momenti oluşur,
  // tek bacak quadriceps ve kalçayı yoğun yükler.
  'shrimp_squat': Exercise(
    name: 'Shrimp Squat',
    leverageFactor: 1.30,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.50,
      MuscleCompartment.glutes: 0.34,
      MuscleCompartment.hamstrings: 0.06,
      MuscleCompartment.calves: 0.06,
      MuscleCompartment.obliques: 0.04,
    },
  ),
  // Tek bacak üzerinde tam derin çömelme; öndeki bacak kalça
  // fleksörleri/karını gererken çalışan bacakta eklem torku ~2x artar.
  'pistol_squat': Exercise(
    name: 'Pistol Squat',
    leverageFactor: 1.40,
    bodyWeightRatio: 1.00,
    compartments: {
      MuscleCompartment.quads: 0.48,
      MuscleCompartment.glutes: 0.32,
      MuscleCompartment.hamstrings: 0.06,
      MuscleCompartment.calves: 0.06,
      MuscleCompartment.core: 0.04,
      MuscleCompartment.obliques: 0.04,
    },
  ),
  // Anti-ekstansiyon izometrik pozisyonda rektus abdominis ve oblikler gövde
  // ağırlığının ~%65'ini stabilize eder (Escamilla et al., 2010).
  'plank': Exercise(
    name: 'Plank',
    leverageFactor: 0.65,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 4.00,
    compartments: {
      MuscleCompartment.core: 0.56,
      MuscleCompartment.obliques: 0.22,
      MuscleCompartment.anteriorDeltoid: 0.12,
      MuscleCompartment.quads: 0.06,
      MuscleCompartment.glutes: 0.04,
    },
  ),
  // Lateral fleksiyon momentine karşı eksternal/internal oblik ve gluteus
  // medius yüksek izometrik direnç üretir (Escamilla et al., 2010).
  'side_plank': Exercise(
    name: 'Side Plank',
    leverageFactor: 0.70,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.50,
    compartments: {
      MuscleCompartment.obliques: 0.56,
      MuscleCompartment.core: 0.18,
      MuscleCompartment.lateralDeltoid: 0.14,
      MuscleCompartment.glutes: 0.12,
    },
  ),
  // Posterior pelvik tilt ve uzun kaldıraçlı kol/bacak uzanımı yüksek rektus
  // abdominis ve oblik aktivasyonu sağlar.
  'hollow_body_hold': Exercise(
    name: 'Hollow Body Hold',
    leverageFactor: 0.85,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.50,
    compartments: {
      MuscleCompartment.core: 0.66,
      MuscleCompartment.obliques: 0.20,
      MuscleCompartment.quads: 0.14,
    },
  ),
  // Paralel bar/halkada düz kol skapular depresyonu triseps, alt trapez, alt
  // göğüs ve kor izometrik stabilizasyonunu gerektirir.
  'support_hold_parallel_bar': Exercise(
    name: 'Support Hold',
    leverageFactor: 0.85,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.50,
    compartments: {
      MuscleCompartment.triceps: 0.32,
      MuscleCompartment.upperBackTraps: 0.18,
      MuscleCompartment.lowerChest: 0.16,
      MuscleCompartment.anteriorDeltoid: 0.16,
      MuscleCompartment.core: 0.10,
      MuscleCompartment.forearms: 0.08,
    },
  ),
  // Skapular depresyon (triseps, alt trapez) ile izometrik kalça/gövde
  // fleksiyonunu (rektus abdominis, rektus femoris) birleştirir.
  'l_sit_hold': Exercise(
    name: 'L-Sit Hold',
    leverageFactor: 1.10,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 2.50,
    compartments: {
      MuscleCompartment.core: 0.26,
      MuscleCompartment.triceps: 0.22,
      MuscleCompartment.quads: 0.14,
      MuscleCompartment.upperBackTraps: 0.12,
      MuscleCompartment.anteriorDeltoid: 0.12,
      MuscleCompartment.lowerChest: 0.08,
      MuscleCompartment.obliques: 0.06,
    },
  ),
  // Tam yerden kesilmiş düz kol planche tutuşunda omuz fleksiyon momenti aşırı
  // ön omuz, klaviküler göğüs ve serratus/trapez torku yaratır.
  'tuck_planche': Exercise(
    name: 'Tuck Planche',
    leverageFactor: 1.35,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 2.00,
    compartments: {
      MuscleCompartment.anteriorDeltoid: 0.38,
      MuscleCompartment.upperChest: 0.12,
      MuscleCompartment.triceps: 0.12,
      MuscleCompartment.midChest: 0.10,
      MuscleCompartment.upperBackTraps: 0.10,
      MuscleCompartment.core: 0.08,
      MuscleCompartment.forearms: 0.06,
      MuscleCompartment.lowerBack: 0.04,
    },
  ),
  // Havlu kalınlığı sürtünme ve kavrama momentini zorlaştırarak ön kol
  // fleksörlerini dominant izometrik sınırlayıcı yapar.
  'towel_dead_hang': Exercise(
    name: 'Towel Dead Hang',
    leverageFactor: 1.00,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.50,
    compartments: {
      MuscleCompartment.forearms: 0.64,
      MuscleCompartment.lats: 0.18,
      MuscleCompartment.upperBackTraps: 0.12,
      MuscleCompartment.core: 0.06,
    },
  ),
  // Prone süpermen pozisyonunda erector spinae ve gluteus maksimus uzun
  // eksende izometrik omurga ekstansiyonu sağlar.
  'arch_body_hold': Exercise(
    name: 'Arch Body Hold',
    leverageFactor: 0.70,
    bodyWeightRatio: 1.00,
    isIsometric: true,
    isoRefSec: 3.50,
    compartments: {
      MuscleCompartment.lowerBack: 0.48,
      MuscleCompartment.glutes: 0.22,
      MuscleCompartment.upperBackTraps: 0.14,
      MuscleCompartment.posteriorDeltoid: 0.08,
      MuscleCompartment.hamstrings: 0.08,
    },
  ),
};
