# AntrenmanKoçum - Proje Kuralları ve Mimari Rehberi

## Teknoloji Yığını
- **Framework:** Flutter (Windows yolu: `C:\src\flutter\bin\flutter.bat`)
- **State Management:** Riverpod 2.x (`@riverpod` / `NotifierProvider`, kalıcı verilerde `keepAlive: true`)
- **Backend & Local:** Firebase Cloud Firestore + `SharedPreferences` (Offline-First mimari)
- **Grafikler:** `fl_chart`

## Tasarım Sistemi (Kesin Kurallar)
- **Tema:** Premium minimal; varsayılan **Açık Tema**, Profil > "Koyu Tema (Dark Mode)" anahtarıyla **Koyu Tema** (`themeModeProvider`, `SharedPreferences` anahtarı `app_theme_mode`). Tokenlar: `lib/presentation/theme/` (`AppPalette.light` / `AppPalette.dark`, `AppColors`, `AppText`, `AppSpace`, `AppRadius`); ortak bileşenler: `lib/presentation/widgets/ui/ui.dart`.
- **Dinamik renkler:** `AppColors.*` ve `AppText.*` aktif paleti okuyan getter'lardır; bu yüzden `const` ifadelerde, `static final`/üst düzey `final` alanlarda veya varsayılan parametre değerlerinde KULLANILMAZ (önbelleğe alınır, tema değişince güncellenmez). Gerekirse getter (`static Color get x => AppColors.y;`) veya build içinde `param ?? AppColors.y` kullanılır. Tema değişince kök (`main.dart`) tüm elementleri yeniden kurar.
- **Yasaklı Renkler:** Eski mor (`#1A1230`), lacivert ve fosforlu neon sarı (`#C2F13A`) KULLANILMAZ. Ekranlarda `Color(0x...)` sabiti yazılmaz; tüm renkler `AppColors`'tan gelir. Mercan `#FF5533` yalnızca `AppColors.activation` üzerinden (açık temada kas aktivasyonu / seçili kas, "+" ve "AKTİF PROGRAM" gibi vurgu etiketleri) kullanılır.
- **Açık palet:** zemin `#F5F6F8`, kart `#FFFFFF`, kenar `#E2E8F0`, metin/CTA obsidyen `#111827` (üstünde beyaz `onAccent`), hazırlık/ilerleme `AppColors.ring` zümrüt `#10B981`, kas aktivasyonu `AppColors.activation` mercan `#FF5533`.
- **Koyu palet:** zemin antrasit-lacivert `#0F131A`, kart `#181E29` / `#1F2633`, kenar `#262F40`, vurgu `accent` / `ring` / `activation` atletik yeşil `#A3E635` (üstünde koyu `onAccent` `#0F131A`); durum ve marka renkleri karanlıkta canlı-pastel tonlardadır.
- **Marka vurguları (ikincil renk dokunuşları):** `AppColors.brandEmerald` `#10B981`, `brandCoral` `#F97316`, `brandCobalt` `#3B82F6`, `brandIndigo` `#6366F1`, `brandAmber` `#F59E0B`, `brandTeal` `#14B8A6` (koyu temada açık tonları). Yalnızca ikon kutucukları (`TintedIconBox`, zemin `AppColors.tint(c)` = açıkta %12, koyuda %18), kas bölgesi renkleri (`MuscleRegionStyle.color`: Göğüs mercan, Sırt kobalt, Omuz kehribar, Kol indigo, Bacak zümrüt, Karın turkuaz), Koç Asistanı butonu, alt navigasyon hap vurgusu (`navHighlight`) ve Bugünün Antrenmanı kartının hazırlık rengine göre üst köşe ışıltısında kullanılır; ana CTA her zaman `accent`.
- **Yüzeyler:** Kart = `AppSurface` (radius 16, padding 20–24, ince `AppColors.hairline` kenar). Kalın/dolu çerçeve ve iç içe kutu yok; bölümler `Hairline` ve geniş boşlukla ayrılır.
- **Vurgu disiplini:** `AppColors.accent` YALNIZCA ana CTA butonlarında (`PrimaryButton`) ve aktif/seçili öğelerde (seçili sekme, segment, hap/filtre, bugün). Dolu `accent` yüzeylerin üzerindeki metin/ikon her zaman `AppColors.onAccent`. `AppColors.volcanic` yalnızca eski kod için `accent` takma adıdır. Durum renkleri: hazır/artış `AppColors.emerald`, toparlanıyor `AppColors.amber`. Grafiklerde seçili olmayan öğeler `AppColors.chartNeutral`.
- **Tipografi:** Sayfa başlığı `AppText.pageTitle` (28, w600, -0.5); bölüm etiketi `SectionHeader` / `AppText.sectionLabel` (11, BÜYÜK HARF, 1.2, soluk gri). Tüm sayısal metrikler (MLI, tekrar, ağırlık, süre, yüzde) `AppText.metric*` ile ve `FontFeature.tabularFigures()` kullanılarak yazılır; fl_chart tooltip'lerinde stil açıkça tabular verilir.
- **İkonlar & Emoji:** Arayüzde emoji KULLANILMAZ. İkonlar yalnızca anlam taşıdığında, `_outlined` varyantında, 16–20px, `textMid`/`textMuted` renkte kullanılır.
- **Anatomik harita & halka:** Kas dağılımı `AnatomicalMuscleMap` (18 kompartıman, ön/arka) ile gösterilir: egzersiz/yük dağılımında ve seçili filtrede varsayılan `AppColors.activation` (yüksek yük tam ton, ikincil yük soluk ton), toparlanma/yorgunlukta `amber`. Hazırlık gibi tek oranlar `SegmentedRing` (varsayılan `AppColors.ring`), doğrusal ilerleme `SegmentedBar` ile çizilir.
- **Opaklık:** `withOpacity` kullanılmaz; `withValues(alpha:)`.

## Egzersiz Kataloğu (Faz 7)
- `lib/domain/data/exercises/calisthenics_exercises.dart` (40) + `bodybuilding_exercises.dart` (40, `ExerciseType.bodybuilding`) → `exerciseCatalog` (80). Uygulama (repository, MLI çözümleyici, kütüphane, program oluşturucu) `exerciseCatalog`'u kullanır.
- `exerciseDatabase` MLI golden fixture'ları ve Firestore katalog senkronizasyonu (sürüm 3) için 38 hareketlik kalistenik çekirdektir; id kümesi DEĞİŞTİRİLMEZ. Biyomekanik değer değişince `kExerciseCatalogVersion` artırılır ve `tool/generate_mli_golden.dart` ile `mli_golden_v2.json` yeniden üretilir. `FakeExerciseRepository.getAllExercises()` de bu 38'i döner; 80'lik katalog `getCatalogExercises()` / `catalogExercises` ile alınır.
- Yeni hareket eklerken: kompartıman ağırlık toplamı 1.00, her 18 kompartıman en az 2 harekette birincil kas, Türkçe açıklama `phase7_exercise_descriptions.dart` biçiminde, süreli hareketler `isTimedExercise` listesinde (`test/exercise_catalog_phase7_test.dart` doğrular).

## Biyomekanik Motor Kuralları
- Kaynak: "Biyomekanik Yük ve Toparlanma Modeli" raporu. 80 hareketin `leverageFactor`, `bodyWeightRatio`, `isIsometric`, `isoRefSec` ve kompartıman ağırlıkları rapordan birebir aktarılmıştır.
- **Birleşik MLI (set başına):** `MLI_set = 10 × ((W_ext + α_BW × BW) / BW) × Lf × N_eq^0.70 × e^(−0.14 × max(0, RIR))` (`mli_calculator.dart`). `W_ext` vücut geliştirmede `loadKg`, kalistenikte `extraWeightKg`; BW yoksa 75 kg.
- **İzometrik Eşdeğerlik:** `N_eq = süre / isoRefSec` (yoksa 3.5 sn). Süreli setlerde `rir` tükenişe kalan saniyedir ve `effectiveRir` ile 0–4 RIR ölçeğine çevrilir.
- **Kas Kompartımanları:** 6 ana grup altında 18 alt kompartıman (Karın bölgesi = `core` + `obliques`). Toplam kas ağırlığı her egzersiz için tam `1.00` olmalıdır. Eşikler (`MLI_MEV`, `MLI_sat`, `τ_base`): `lib/domain/data/compartment_thresholds.dart`.
- **Doza bağlı toparlanma:** `F = min(1, F_prev + MLI_i / MLI_sat_i)`, `τ_req = τ_base × F^0.80`, `p = clamp(t/τ_req, 0, 1)`, `R(t) = 100 × (1 − F × (1 − p)^1.8)` (hızlı başlayan concave eğri, `recovery_curve.dart`; τ_base/MLI_sat tablosu değişmez), "Yeterli Çalıştı" ⇔ `MLI_i ≥ MLI_MEV_i` (`recovery_calculator.dart`). Eski kayıtlarda `fatigue` yoksa 1.0 kabul edilir.
- **Hazırbulunuşluk etiketleri (`RecoveryReadiness`):** `≥ %80` "Antrenmana Hazır" (`emerald`), `%50–79` "Kısmi Toparlanma" (`amber`), `< %50` "Dinlenme Önerilir" (`danger`); renk `recovery_readiness_style.dart`. Koç Asistanı da %80 eşiğini kullanır.
- **Uyaran sınıflandırması:** Yetersiz `MLI_i < MEV_i`, Optimal `MEV_i ≤ MLI_i ≤ sat_i`, Aşırı Yük `MLI_i > sat_i` (`evaluateCompartmentLoad`). Bölge etiketi alt kompartımanlarından türetilir: biri doyumu aşarsa Aşırı Yük, değilse biri MEV'e ulaşırsa Optimal (`evaluateRegionLoad`). Sabit bölge eşiği kullanılmaz.

## Kod Kalitesi & Doğrulama
- `build()` metotları içinde asla `FutureBuilder` veya veritabanı sorgusu çağrılmaz; veriler önbellekli Riverpod provider'larından okunur.
- Route argümanlarında doğrudan `as` cast yapılmaz; `is!` ile güvenli tip kontrolü uygulanır.
- Büyük değişikliklerden sonra mutlaka `C:\src\flutter\bin\flutter.bat analyze` çalıştırılarak **0 issue** doğrulanır.