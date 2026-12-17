// lib/domain/services/coach_assistant_service.dart
//
// Bağlam duyarlı biyomekanik koç asistanı: tamamen çevrimdışı, kural tabanlı
// Türkçe niyet eşleştirme. Yanıtlar uygulamanın canlı verisinden (18
// kompartımanlı toparlanma durumu + 80 hareketlik katalog) üretilir; harici
// API / internet bağımlılığı yoktur.

import 'package:calisthenics_app/core/utils/exercise_unit.dart';
import 'package:calisthenics_app/domain/data/compartment_thresholds.dart';
import 'package:calisthenics_app/domain/enums/exercise_level.dart';
import 'package:calisthenics_app/domain/enums/exercise_type.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/coach_user_context.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';
import 'package:calisthenics_app/domain/services/recovery_curve.dart';

/// Kullanıcı mesajından çıkarılan niyet.
enum CoachIntent {
  /// "Bugün ne çalışayım?", "yorgun muyum?" → canlı toparlanma analizi.
  recoveryToday,

  /// "Toparlanma oranım neden %0 değil?" → doza bağlı model açıklaması.
  recoveryExplanation,

  /// "Hiç bilgim yok", "evde ekipmansız" → başlangıç programı.
  beginnerProgram,

  /// "Göğüs", "sırt", "bacak" … → bölge bazlı hareket listesi.
  regionExercises,

  /// RIR / MLI / MEV / MRV / kas ağrısı açıklamaları.
  terms,

  /// "Profilim", "rütbem", "programım" → kullanıcı bağlamı özeti.
  profileSummary,

  /// Selamlaşma.
  greeting,

  /// Anlaşılamayan mesaj.
  fallback,
}

/// Yanıt kartının altında sunulan aksiyon.
enum CoachActionType {
  /// Başlangıç programını aktif program olarak kaydedip ilk günü başlatır.
  applyBeginnerProgram,
}

/// Yanıtta önerilen, dokunulabilir hareket.
class CoachExerciseSuggestion {
  const CoachExerciseSuggestion({required this.exercise, required this.reason});

  final Exercise exercise;

  /// Neden önerildiği (kısa, sade Türkçe).
  final String reason;
}

/// Bir bölgenin canlı toparlanma yüzdesi (0–100).
class CoachRegionReadiness {
  const CoachRegionReadiness({required this.region, required this.percent});

  final MuscleRegion region;
  final int percent;
}

/// Asistanın tek yanıtı.
class CoachReply {
  const CoachReply({
    required this.intent,
    required this.text,
    this.exercises = const [],
    this.regions = const [],
    this.action,
    this.suggestions = const [],
  });

  final CoachIntent intent;

  /// Paragraflar `\n\n`, maddeler `• ` ile ayrılmış düz metin.
  final String text;
  final List<CoachExerciseSuggestion> exercises;
  final List<CoachRegionReadiness> regions;
  final CoachActionType? action;

  /// Yanıtın altında gösterilecek öneri çipleri.
  final List<String> suggestions;

  /// Metnin başına kişisel bir giriş paragrafı ekler.
  CoachReply withLead(String lead) => CoachReply(
        intent: intent,
        text: '$lead\n\n$text',
        exercises: exercises,
        regions: regions,
        action: action,
        suggestions: suggestions,
      );

  /// Metnin sonuna bir paragraf ekler.
  CoachReply withTail(String tail) => CoachReply(
        intent: intent,
        text: '$text\n\n$tail',
        exercises: exercises,
        regions: regions,
        action: action,
        suggestions: suggestions,
      );
}

/// Yeni başlayanlar için tek dokunuşla gönderilen hızlı sorular.
const List<String> kCoachQuickQuestions = [
  'Hiç bilgim yok, nasıl başlamalıyım?',
  'Bugün hangi bölgeyi çalışmalıyım?',
  'RIR ve MLI nedir?',
  'Evde ekipmansız program öner',
  'Toparlanma oranım neden %0 değil?',
];

/// "Antrenmana Hazır" sayılan bölge toparlanma eşiği (%).
const int kCoachRestedThreshold = kReadyToTrainPercent;

/// Eşiği aşan bölgeler için kullanıcıya gösterilen durum etiketi.
const String kCoachReadyLabel = 'Antrenmana Hazır'; // RecoveryReadiness.ready

/// Başlangıç programı kaydının sabit id'si (tekrar uygulanınca çoğalmaz).
const String kCoachBeginnerProgramId = 'coach_beginner_program';

/// Başlangıç programının hareketleri, hedefleri ve gerekçeleri.
const List<({String id, int sets, int value, String reason})>
    kCoachBeginnerPlan = [
  (
    id: 'incline_push_up',
    sets: 3,
    value: 10,
    reason: 'Eller yüksekte olduğu için vücut ağırlığının yaklaşık yarısını '
        'itersin. Göğüs, ön omuz ve trisepse güvenli bir giriş.',
  ),
  (
    id: 'australian_row',
    sets: 3,
    value: 8,
    reason: 'Barfiksin ilk basamağı. Sağlam bir masa ya da alçak bar yeterli; '
        'kanat ve üst sırt kaslarını çalıştırır, itiş hareketlerini dengeler.',
  ),
  (
    id: 'standard_squat',
    sets: 3,
    value: 12,
    reason: 'Ekipmansız bacak temeli: quadriceps, kalça ve hamstringleri '
        'birlikte çalıştırır, günlük hareketleri kolaylaştırır.',
  ),
  (
    id: 'plank',
    sets: 3,
    value: 30,
    reason: 'Karın ve gövde dengesini kurar; diğer tüm hareketlerde beli '
        'korumanı sağlar. Süreli bir tutuş, saniye ile ölçülür.',
  ),
];

/// Türkçe metni eşleştirme için sadeleştirir: küçük harf (İ → i, I → ı),
/// Türkçe karakterler ASCII karşılıklarına, noktalama boşluğa.
String normalizeTurkish(String input) {
  final lowered = input.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  const map = {
    'ç': 'c',
    'ğ': 'g',
    'ı': 'i',
    'ö': 'o',
    'ş': 's',
    'ü': 'u',
    'â': 'a',
    'î': 'i',
    'û': 'u',
  };
  final buffer = StringBuffer();
  for (final rune in lowered.runes) {
    final ch = String.fromCharCode(rune);
    final mapped = map[ch] ?? ch;
    if (RegExp(r'[a-z0-9%]').hasMatch(mapped)) {
      buffer.write(mapped);
    } else {
      buffer.write(' ');
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Kural tabanlı, çevrimdışı koç yanıt motoru.
class CoachAssistantService {
  CoachAssistantService({required List<Exercise> catalog})
      : _catalog = List.unmodifiable(catalog),
        _byId = {for (final e in catalog) e.id: e};

  final List<Exercise> _catalog;
  final Map<String, Exercise> _byId;

  /// Bölge anahtar kelime kökleri (normalize edilmiş; ek alabilir).
  static const Map<MuscleRegion, List<String>> _regionStems = {
    MuscleRegion.chest: ['gogus', 'gogs', 'pektoral'],
    MuscleRegion.back: ['sirt', 'kanat', 'lats'],
    MuscleRegion.shoulders: ['omuz', 'deltoid'],
    MuscleRegion.arms: ['kol', 'biseps', 'triseps', 'pazu'],
    MuscleRegion.core: ['karin', 'karn', 'core', 'oblik', 'six'],
    MuscleRegion.legs: ['bacak', 'kalca', 'baldir', 'squat', 'quad'],
  };

  /// Bölge kökü sayılmaması gereken sözcükler ("kolay" ≠ kol).
  static const Set<String> _regionStopWords = {
    'kolay',
    'kolayca',
    'kolaylik',
    'latin',
  };

  /// Ana giriş noktası: [message] için [recovery] durumuna göre yanıt üretir.
  /// [user] verilirse yanıtlar kullanıcının adı, rütbesi, ortamı, hedefi ve
  /// aktif programıyla kişiselleştirilir.
  CoachReply reply(
    String message, {
    required MuscleRecoveryState recovery,
    required DateTime now,
    CoachUserContext? user,
  }) {
    final text = normalizeTurkish(message);
    final tokens = text.split(' ').where((t) => t.isNotEmpty).toList();
    final intent = detectIntent(message);
    final mentionsHome = _hasAny(text, tokens, _homeKeys);
    switch (intent) {
      case CoachIntent.recoveryExplanation:
        final base = _recoveryExplanation(recovery, now);
        return user == null ? base : base.withLead('${user.firstName}, '
            'toparlanma hesabını senin son antrenmanlarına göre anlatayım.');
      case CoachIntent.recoveryToday:
        return _personalRecoveryToday(recoveryToday(recovery, now), user);
      case CoachIntent.beginnerProgram:
        return _personalBeginner(
          beginnerProgram(atHome: mentionsHome || (user?.trainsAtHome ?? false)),
          user,
        );
      case CoachIntent.regionExercises:
        final region = detectRegion(message)!;
        final fromProfile = !mentionsHome && (user?.trainsWithoutEquipment ?? false);
        final base = regionExercises(
          region,
          bodyweightOnly: mentionsHome || fromProfile,
        );
        if (user == null) return base;
        return base.withLead(fromProfile
            ? '${user.firstName}, ekipmansız çalıştığın için yalnızca vücut '
                'ağırlığıyla yapılan hareketleri seçtim.'
            : '${user.firstName}, ${region.label.toLowerCase()} için '
                'önerilerim:');
      case CoachIntent.terms:
        return explainTerms(message);
      case CoachIntent.profileSummary:
        return profileSummary(user, now);
      case CoachIntent.greeting:
        return user == null ? _greeting() : personalGreeting(user, now);
      case CoachIntent.fallback:
        return user == null
            ? fallback()
            : fallback().withLead('${user.firstName}, bunu tam anlayamadım.');
    }
  }

  // ─── Kişiselleştirme ─────────────────────────────────────────────────────

  /// Kullanıcının adı ve bilinen durumuyla açılış / selam yanıtı. Metin her
  /// zaman "ben koç asistanın" ifadesini içerir. Açılış mesajında hızlı
  /// sorular ekranın üstünde durduğu için [withSuggestions] `false` verilir.
  CoachReply personalGreeting(
    CoachUserContext user,
    DateTime now, {
    bool withSuggestions = true,
  }) {
    final buffer = StringBuffer('Merhaba ${user.firstName}, ben koç '
        'asistanın.');
    final profile = user.trainingProfile;
    if (profile != null) {
      buffer.write(' ${profile.overallRank.label} rütbesindesin; '
          '${_whereLabel(profile.environment)} haftada '
          '${profile.daysPerWeek} gün ${profile.goal.label.toLowerCase()} '
          'hedefiyle çalışıyorsun.');
    } else {
      buffer.write(' Seviye testini yaparsan rütbene ve ortamına göre '
          'program önerebilirim.');
    }
    final program = user.activeProgram;
    if (program != null) {
      buffer.write(' Aktif programın: ${program.name} '
          '(${program.days.length} gün).');
    }
    if (user.streakDays > 1) {
      buffer.write(' ${user.streakDays} günlük serin devam ediyor.');
    }
    buffer.write('\n\nCanlı toparlanma verini ve 80 hareketlik kataloğu '
        'kullanarak bugün ne çalışacağını, nasıl ilerleyeceğini ve RIR, MLI '
        'gibi terimlerin ne anlama geldiğini anlatabilirim. Yukarıdaki '
        'sorulardan birine dokun ya da kendi sorunu yaz.');
    return CoachReply(
      intent: CoachIntent.greeting,
      text: buffer.toString(),
      suggestions: withSuggestions ? kCoachQuickQuestions : const [],
    );
  }

  /// "Beni tanıyor musun?" yanıtı: kullanıcı bağlamının tam özeti.
  CoachReply profileSummary(CoachUserContext? user, DateTime now) {
    if (user == null) {
      return const CoachReply(
        intent: CoachIntent.profileSummary,
        text: 'Henüz senin hakkında kayıtlı bir bilgim yok. Profil '
            'sekmesinden seviye testini yaparsan rütbeni, ortamını ve hedefini '
            'öğrenip yanıtlarımı sana göre ayarlarım.',
        suggestions: kCoachQuickQuestions,
      );
    }
    final next = user.trainingProfile == null
        ? 'Sıradaki adım: Profil sekmesinden seviye testini yap; rütbene ve '
            'ortamına göre sana özel program oluşturayım.'
        : user.activeProgram == null
            ? 'Sıradaki adım: Program sekmesinde "Bana Özel Program Oluştur" '
                'ile rütbene uygun haftalık planını kur.'
            : 'Sıradaki adım: Toparlanması %$kCoachRestedThreshold üzerindeki '
                'bölgelerle programına devam et.';
    return CoachReply(
      intent: CoachIntent.profileSummary,
      text: '${user.firstName}, senin hakkında bildiklerim:\n\n'
          '${user.toSummary(now)}\n\n$next',
      suggestions: const [
        'Bugün hangi bölgeyi çalışmalıyım?',
        'RIR ve MLI nedir?',
      ],
    );
  }

  /// Cümle içi ortam ifadesi ("evde ekipmansız", "spor salonunda").
  static String _whereLabel(TrainingEnvironment env) => switch (env) {
        TrainingEnvironment.homeNoEquipment => 'evde ekipmansız',
        TrainingEnvironment.homeBasic => 'evde temel setle',
        TrainingEnvironment.gym => 'spor salonunda',
      };

  CoachReply _personalRecoveryToday(CoachReply base, CoachUserContext? user) {
    if (user == null) return base;
    var reply = base.withLead('${user.firstName}, bugünkü durumun:');
    final program = user.activeProgram;
    if (program != null && program.days.isNotEmpty) {
      reply = reply.withTail('Aktif programın ${program.name}: '
          '${program.daysLine}. Hazır bölgeleri çalıştıran günü seçebilirsin.');
    }
    return reply;
  }

  CoachReply _personalBeginner(CoachReply base, CoachUserContext? user) {
    if (user == null) return base;
    final profile = user.trainingProfile;
    if (profile == null) {
      return base.withLead('${user.firstName}, seninle temelden başlayalım.');
    }
    if (profile.overallRank.index > AthleteRank.rising.index) {
      return base.withLead('${user.firstName}, seviye testine göre '
          '${profile.overallRank.label} rütbesindesin; bu başlangıç planı '
          'sana hafif gelebilir. Program sekmesindeki "Bana Özel Program '
          'Oluştur" ${profile.environment.label} ortamına ve '
          '${profile.goal.label} hedefine göre daha uygun bir plan kurar.');
    }
    return base.withLead('${user.firstName}, ${profile.overallRank.label} '
        'rütbesi için bu plan tam yerinde.');
  }

  // ─── Niyet algılama ──────────────────────────────────────────────────────

  static const List<String> _termKeys = [
    'rir',
    'mli',
    'mev',
    'mrv',
    'kas agri',
    'agri',
    'doms',
    'tukenis',
  ];
  static const List<String> _todayKeys = [
    'bugun',
    'ne calis',
    'neyi calis',
    'hangi bolge',
    'hangi kas',
    'dinlenmis',
    'dinlendi',
    'yorgun',
    'hazir mi',
    'hazir olan',
    'antrenman yapabilir',
  ];
  static const List<String> _beginnerKeys = [
    'baslangic',
    'basla',
    'bilgim yok',
    'hic bilmiyorum',
    'yeni basl',
    'acemi',
    'sifirdan',
    'nereden',
  ];
  static const List<String> _homeKeys = [
    'evde',
    'ev icin',
    'ekipmansiz',
    'ekipman',
    'aletsiz',
    'malzemesiz',
  ];
  static const List<String> _recoveryKeys = ['toparlan', 'recovery'];
  static const List<String> _profileKeys = [
    'profil',
    'seviyem',
    'rutbe',
    'programim',
    'beni tani',
    'beni bil',
    'hakkimda',
    'bilgilerim',
    'istatistik',
    'ozetim',
    'serim',
  ];
  static const List<String> _greetingKeys = [
    'merhaba',
    'selam',
    'hey',
    'gunaydin',
    'iyi aksamlar',
  ];

  /// [message] için niyeti belirler. Öncelik: toparlanma açıklaması →
  /// terimler → canlı toparlanma → başlangıç / ev → bölge → genel
  /// toparlanma → selam → yedek.
  CoachIntent detectIntent(String message) {
    final text = normalizeTurkish(message);
    final tokens = text.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return CoachIntent.fallback;

    final mentionsRecovery = _hasAny(text, tokens, _recoveryKeys);
    final asksWhy = tokens.any((t) => t.startsWith('neden') || t == 'niye' ||
        t.startsWith('nicin'));
    final zero = text.contains('%0') ||
        tokens.contains('0') ||
        tokens.any((t) => t.startsWith('sifir') && t != 'sifirdan');
    if (mentionsRecovery && (asksWhy || zero)) {
      return CoachIntent.recoveryExplanation;
    }

    final region = detectRegion(message);
    if (_hasAny(text, tokens, _termKeys)) {
      return CoachIntent.terms;
    }
    if (_hasAny(text, tokens, _profileKeys)) return CoachIntent.profileSummary;
    if (_hasAny(text, tokens, _todayKeys)) return CoachIntent.recoveryToday;
    if (region != null) return CoachIntent.regionExercises;
    if (_hasAny(text, tokens, _beginnerKeys) ||
        _hasAny(text, tokens, _homeKeys)) {
      return CoachIntent.beginnerProgram;
    }
    if (mentionsRecovery) return CoachIntent.terms;
    if (_hasAny(text, tokens, _greetingKeys)) return CoachIntent.greeting;
    return CoachIntent.fallback;
  }

  /// Mesajda geçen ilk kas bölgesi (yoksa `null`).
  MuscleRegion? detectRegion(String message) {
    final tokens = normalizeTurkish(message).split(' ');
    for (final token in tokens) {
      if (token.isEmpty || _regionStopWords.contains(token)) continue;
      for (final entry in _regionStems.entries) {
        for (final stem in entry.value) {
          // Kısa kökler (lat, kol, six) tam sözcük ya da Türkçe ek ile.
          if (token.startsWith(stem) &&
              (stem.length > 3 || token.length <= stem.length + 6)) {
            return entry.key;
          }
        }
      }
    }
    return null;
  }

  /// Anahtar çok sözcüklüyse metinde, tek sözcükse token başında aranır.
  static bool _hasAny(String text, List<String> tokens, List<String> keys) {
    for (final key in keys) {
      if (key.contains(' ')) {
        if (text.contains(key)) return true;
      } else if (tokens.any((t) => t.startsWith(key))) {
        return true;
      }
    }
    return false;
  }

  // ─── Canlı toparlanma ────────────────────────────────────────────────────

  /// Kompartımanın [now] anındaki toparlanma yüzdesi (kayıt yoksa 100).
  static int compartmentPercent(
    MuscleRecoveryState recovery,
    MuscleCompartment c,
    DateTime now,
  ) {
    final record = recovery.compartments[c];
    if (record == null || record.isReadyAt(now)) return 100;
    return (record.progressAt(now) * 100).round().clamp(0, 100);
  }

  /// 6 bölgenin canlı toparlanma yüzdeleri (en düşük kompartımanı).
  static List<CoachRegionReadiness> regionReadiness(
    MuscleRecoveryState recovery,
    DateTime now,
  ) {
    return [
      for (final region in MuscleRegion.values)
        CoachRegionReadiness(
          region: region,
          percent: region.compartments
              .map((c) => compartmentPercent(recovery, c, now))
              .fold(100, (a, b) => a < b ? a : b),
        ),
    ];
  }

  /// "Bugün ne çalışayım?" yanıtı: %80+ (Antrenmana Hazır) bölgeler ve
  /// onlara uygun 3 hareket.
  CoachReply recoveryToday(MuscleRecoveryState recovery, DateTime now) {
    final readiness = regionReadiness(recovery, now)
      ..sort((a, b) => b.percent.compareTo(a.percent));
    final rested =
        readiness.where((r) => r.percent >= kCoachRestedThreshold).toList();
    final tired =
        readiness.where((r) => r.percent < kCoachRestedThreshold).toList();

    final percents = {
      for (final c in MuscleCompartment.values)
        c: compartmentPercent(recovery, c, now),
    };
    final picks = _pickForRested(percents, count: 3);

    final buffer = StringBuffer();
    if (recovery.isEmpty) {
      buffer.write('Henüz kayıtlı bir antrenmanın yok, bu yüzden 18 kas '
          'kompartımanının hepsi %100 hazır görünüyor. İlk antrenmanı '
          'tam vücut yapmak için harika bir gün!');
    } else if (rested.isEmpty) {
      buffer.write('Bugün hiçbir bölge %$kCoachRestedThreshold eşiğine '
          'ulaşmamış. Vücudun hâlâ toparlanıyor; hafif yürüyüş, esneme ya da '
          'tam dinlenme en akıllıca seçim. Yine de çalışmak istersen en '
          'dinlenmiş kaslara yönelik hafif hareketler:');
    } else {
      buffer.write('Canlı toparlanma verine göre $kCoachReadyLabel '
          '(%$kCoachRestedThreshold+) bölgelerin: '
          '${rested.map((r) => '${r.region.label} %${r.percent}').join(', ')}.');
      if (tired.isNotEmpty) {
        buffer.write('\n\nHâlâ toparlanan: '
            '${tired.map((r) => '${r.region.label} %${r.percent}').join(', ')}. '
            'Bu bölgeleri bugün zorlamamak, gelişimini hızlandırır.');
      }
      buffer.write('\n\nBugün için önerdiğim 3 hareket:');
    }

    return CoachReply(
      intent: CoachIntent.recoveryToday,
      text: buffer.toString(),
      regions: readiness,
      exercises: picks,
      suggestions: const ['Toparlanma oranım neden %0 değil?', 'RIR ve MLI nedir?'],
    );
  }

  /// Dinlenmiş kompartımanlara en çok, yorgunlara en az yük bindiren 3
  /// hareket; mümkünse farklı ana bölgelerden.
  List<CoachExerciseSuggestion> _pickForRested(
    Map<MuscleCompartment, int> percents, {
    required int count,
  }) {
    final candidates = _catalog.where((e) =>
        e.level != ExerciseLevel.advanced && e.compartmentWeights.isNotEmpty);
    // Hiç dinlenmiş kompartıman yoksa en az yorgun kaslara yönelinir.
    final anyRested = percents.values.any((p) => p >= kCoachRestedThreshold);
    final scored = <(Exercise, double)>[];
    for (final e in candidates) {
      var score = 0.0;
      e.compartmentWeights.forEach((c, w) {
        final p = percents[c] ?? 100;
        if (!anyRested) {
          score += w * p / 100;
        } else if (p >= kCoachRestedThreshold) {
          score += w;
        } else {
          score -= w * 1.5 * (1 - p / 100) + w * 0.5;
        }
      });
      // Yeni başlayanlar için başlangıç seviyesi ve vücut ağırlığı öne çıkar.
      if (e.level == ExerciseLevel.beginner) score += 0.05;
      if (e.type == ExerciseType.calisthenics) score += 0.03;
      scored.add((e, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));

    final chosen = <Exercise>[];
    final usedRegions = <MuscleRegion>{};
    for (final (e, s) in scored) {
      if (chosen.length == count) break;
      if (s <= 0) break;
      final region = primaryRegion(e);
      if (usedRegions.contains(region)) continue;
      chosen.add(e);
      usedRegions.add(region);
    }
    for (final (e, s) in scored) {
      if (chosen.length == count) break;
      if (s <= 0 || chosen.contains(e)) continue;
      chosen.add(e);
    }
    return [
      for (final e in chosen)
        CoachExerciseSuggestion(
          exercise: e,
          reason: _restedReason(e, percents),
        ),
    ];
  }

  String _restedReason(Exercise e, Map<MuscleCompartment, int> percents) {
    final top = e.compartmentWeights.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final parts = [
      for (final entry in top.take(2))
        '${entry.key.label} %${percents[entry.key] ?? 100}',
    ];
    return 'Ana yükü dinlenmiş kaslarda: ${parts.join(' · ')}';
  }

  /// Hareketin en çok yük bindirdiği ana bölge.
  static MuscleRegion primaryRegion(Exercise e) {
    final sums = regionShares(e);
    MuscleRegion best = MuscleRegion.chest;
    var bestValue = -1.0;
    sums.forEach((r, v) {
      if (v > bestValue) {
        best = r;
        bestValue = v;
      }
    });
    return best;
  }

  /// Hareketin bölge bazlı yük payları (toplam 1.00).
  static Map<MuscleRegion, double> regionShares(Exercise e) {
    final sums = <MuscleRegion, double>{};
    e.compartmentWeights.forEach((c, w) {
      sums[c.region] = (sums[c.region] ?? 0) + w;
    });
    return sums;
  }

  CoachReply _recoveryExplanation(MuscleRecoveryState recovery, DateTime now) {
    final buffer = StringBuffer(
      'Güzel soru! Toparlanma oranı bir "açık / kapalı" düğmesi değil, '
      'kasın ne kadar yorulduğuna göre hesaplanır.\n\n'
      '• Her antrenmandan sonra kasın aldığı yük (MLI), o kasın doyum '
      'sınırıyla karşılaştırılır: Yorgunluk F = MLI / doyum (en fazla 1).\n'
      '• Antrenman biter bitmez toparlanma R = 100 × (1 − F) olur. Yani '
      'kası doyum sınırına kadar zorlamadıysan oran hiçbir zaman %0\'a '
      'düşmez; örneğin doyumun yarısı kadar yük aldıysan %50\'den başlarsın.\n'
      '• Ardından oran, gereken süre boyunca (τ_req = τ_base × F^0.80) '
      '%100\'e çıkar. Eğri hızlı başlar: ilk saatlerde enerji depoları ve '
      'sinir sistemi hızla yenilenir, sürenin yarısında yorgunluğun ~%70\'i '
      'gider. Hafif yük = kısa toparlanma.\n'
      '• %80 ve üstü "Antrenmana Hazır", %50–79 "Kısmi Toparlanma", '
      '%50 altı "Dinlenme Önerilir" olarak gösterilir.',
    );

    _WorstCompartment? worst;
    for (final c in MuscleCompartment.values) {
      final record = recovery.compartments[c];
      if (record == null || record.isReadyAt(now)) continue;
      final percent = compartmentPercent(recovery, c, now);
      if (worst == null || percent < worst.percent) {
        worst = _WorstCompartment(
          compartment: c,
          percent: percent,
          fatigue: record.fatigue,
          hoursLeft: record.remainingAt(now).inMinutes / 60,
        );
      }
    }
    if (worst != null) {
      final t = kCompartmentThresholds[worst.compartment];
      buffer.write('\n\nSenin verinden örnek: ${worst.compartment.label} '
          'şu an %${worst.percent}. Son antrenmanda yorgunluğu '
          'F = ${worst.fatigue.toStringAsFixed(2)} olmuş, yani en düşük '
          'noktası %${(100 * (1 - worst.fatigue)).round()} idi. Tam hazır '
          'olmasına yaklaşık ${worst.hoursLeft.ceil()} saat kaldı'
          '${t == null ? '' : ' (tam doyumda bu süre ${t.baseRecoveryHours.round()} saat olurdu)'}.');
    } else {
      buffer.write('\n\nŞu an toparlanmakta olan bir kasın yok; bütün '
          'kompartımanların %100 hazır.');
    }
    return CoachReply(
      intent: CoachIntent.recoveryExplanation,
      text: buffer.toString(),
      regions: recovery.isEmpty ? const [] : regionReadiness(recovery, now),
      suggestions: const ['Bugün hangi bölgeyi çalışmalıyım?', 'MEV ve MRV nedir?'],
    );
  }

  // ─── Başlangıç programı ──────────────────────────────────────────────────

  /// Başlangıç programının hareketleri (katalogda olanlar).
  List<CoachExerciseSuggestion> get beginnerExercises => [
        for (final item in kCoachBeginnerPlan)
          if (_byId[item.id] != null)
            CoachExerciseSuggestion(exercise: _byId[item.id]!, reason: item.reason),
      ];

  /// Yeni başlayanlar için ekipmansız tam vücut programı.
  CoachReply beginnerProgram({bool atHome = false}) {
    final intro = atHome
        ? 'Evde, ekipman olmadan çok iyi bir temel kurabilirsin. Vücut '
            'ağırlığıyla çalışan 4 temel hareketten oluşan tam vücut programı:'
        : 'Hiç bilgin olmaması sorun değil, herkes buradan başladı! '
            'Kalistenik kataloğundaki en güvenli 4 başlangıç hareketiyle '
            'tam vücut çalışacağız:';
    final lines = [
      for (final item in kCoachBeginnerPlan)
        if (_byId[item.id] != null)
          '• ${_byId[item.id]!.name}: ${item.sets} set × ${item.value}'
              '${isTimedExercise(exerciseName: _byId[item.id]!.name, exerciseId: item.id) ? ' sn' : ' tekrar'}',
    ];
    final text = '$intro\n\n${lines.join('\n')}\n\n'
        'Haftada 3 gün (örneğin Pazartesi, Çarşamba, Cuma) yap. Her sette '
        'tükenişe 2–3 tekrar kalınca bırak (RIR 2–3). Hareket kolaylaşınca '
        'tekrar sayısını artır, sonra bir sonraki basamağa geç.';
    return CoachReply(
      intent: CoachIntent.beginnerProgram,
      text: text,
      exercises: beginnerExercises,
      action: CoachActionType.applyBeginnerProgram,
      suggestions: const ['RIR ve MLI nedir?', 'Bugün hangi bölgeyi çalışmalıyım?'],
    );
  }

  /// Başlangıç programını kaydedilebilir [CustomProgram] olarak üretir
  /// (haftada 3 tam vücut günü).
  CustomProgram buildBeginnerProgram(DateTime now) {
    final exercises = [
      for (final item in kCoachBeginnerPlan)
        if (_byId[item.id] != null)
          CustomProgramExercise(
            exerciseId: item.id,
            exerciseName: _byId[item.id]!.name,
            sets: item.sets,
            value: item.value,
            isTimed: isTimedExercise(
              exerciseName: _byId[item.id]!.name,
              exerciseId: item.id,
            ),
          ),
    ];
    return CustomProgram(
      id: kCoachBeginnerProgramId,
      name: 'Başlangıç Programı',
      daysCount: 3,
      days: [
        for (var i = 1; i <= 3; i++)
          CustomProgramDay(
            dayIndex: i,
            name: 'Tam Vücut $i',
            exercises: exercises,
          ),
      ],
      createdAt: now,
    );
  }

  // ─── Bölge bazlı hareketler ──────────────────────────────────────────────

  /// [region] ağırlıklı başlangıç / orta seviye hareketler (en fazla [limit]).
  List<Exercise> exercisesForRegion(
    MuscleRegion region, {
    bool bodyweightOnly = false,
    int limit = 6,
  }) {
    final matches = _catalog.where((e) {
      if (e.level == ExerciseLevel.advanced) return false;
      if (bodyweightOnly && e.type != ExerciseType.calisthenics) return false;
      return (regionShares(e)[region] ?? 0) >= 0.45;
    }).toList()
      ..sort((a, b) {
        final level = a.level.index.compareTo(b.level.index);
        if (level != 0) return level;
        return (regionShares(b)[region] ?? 0)
            .compareTo(regionShares(a)[region] ?? 0);
      });
    return matches.take(limit).toList();
  }

  CoachReply regionExercises(MuscleRegion region, {bool bodyweightOnly = false}) {
    final list = exercisesForRegion(region, bodyweightOnly: bodyweightOnly);
    final exercises = [
      for (final e in list)
        CoachExerciseSuggestion(
          exercise: e,
          reason: '${e.level == ExerciseLevel.beginner ? 'Başlangıç' : 'Orta'}'
              ' · ${e.type == ExerciseType.calisthenics ? 'Vücut ağırlığı' : 'Ağırlık / makine'}'
              ' · ${region.label} payı %${((regionShares(e)[region] ?? 0) * 100).round()}',
        ),
    ];
    final text = exercises.isEmpty
        ? '${region.label} bölgesi için uygun bir hareket bulamadım.'
        : '${region.label} için 80 hareketlik katalogdan başlangıç ve orta '
            'seviyedeki en etkili ${exercises.length} hareket. Önce '
            'başlangıç seviyesindekilerde formu oturt; hareketin adına '
            'dokunarak form önizlemesini açabilirsin.';
    return CoachReply(
      intent: CoachIntent.regionExercises,
      text: text,
      exercises: exercises,
      suggestions: const ['Bugün hangi bölgeyi çalışmalıyım?'],
    );
  }

  // ─── Terimler ────────────────────────────────────────────────────────────

  static const String _rirText =
      'RIR (Reps in Reserve, "yedekte kalan tekrar"): Seti bitirdiğinde '
      'daha kaç temiz tekrar yapabilirdin? 10 şınav çektin ve 2 tane daha '
      'zorlansan yapardın → RIR 2. Yeni başlayanlar için en iyi aralık '
      'RIR 2–3: hem yeterince zorlar hem form bozulmaz. Süreli hareketlerde '
      '(plank gibi) tükenişe kalan saniye sayılır.';
  static const String _mliText =
      'MLI (Kas Yük İndeksi): Bir setin kasına ne kadar iş bindirdiğini '
      'tek sayıyla gösterir. Hareketin zorluğu (kaldıraç), taşıdığın ağırlık, '
      'tekrar sayısı ve RIR birlikte hesaba katılır; RIR düştükçe (tükenişe '
      'yaklaştıkça) MLI artar. Sonra bu yük 18 kas kompartımanına paylaştırılır: '
      'örneğin şınavda yükün en büyük kısmı orta göğse gider.';
  static const String _mevText =
      'MEV (Minimum Etkili Hacim): Bir kasın gelişmesi için bir antrenmanda '
      'alması gereken en az yük. Uygulamada bir kompartımanın MLI\'ı MEV\'e '
      'ulaştığında "Yeterli Çalıştı" görürsün. Altında kalırsan antrenman '
      '"Yetersiz" sayılır; boşa değil ama gelişim yavaşlar.';
  static const String _mrvText =
      'MRV (Maksimum Toparlanabilir Hacim): Kasın toparlanabileceği en fazla '
      'yük. Uygulamada buna doyum sınırı (MLI_sat) diyoruz; bu sınırı aşan '
      'yük "Aşırı Yük" olarak işaretlenir ve toparlanmayı uzatır. Hedef: '
      'MEV ile doyum arasındaki "Optimal" bölgede kalmak.';
  static const String _recoveryText =
      'Toparlanma: Antrenman kası yorar, büyüme ise dinlenirken olur. '
      'Uygulama her kas için yorgunluğu (F) hesaplar ve toparlanma yüzdesini '
      'zamanla %100\'e çıkarır. Hafif çalışılan kas birkaç saatte, doyumuna '
      'kadar çalışılan kas 2–3 günde hazır olur. %80 ve üstü bölgeler '
      '"Antrenmana Hazır" sayılır; '
      'onları gönül rahatlığıyla çalışabilirsin.';
  static const String _sorenessText =
      'Kas ağrısı (DOMS): Antrenmandan 24–72 saat sonra hissedilen gecikmeli '
      'ağrı normaldir, özellikle ilk haftalarda. Kasın zarar gördüğü değil, '
      'yeni bir yüke uyum sağladığı anlamına gelir. Hafif hareket, yeterli uyku '
      've protein iyi gelir. Keskin, eklemde ya da tek tarafta artan ağrıda '
      'ise dur ve dinlen. Düzenli antrenmanla bu ağrı belirgin şekilde azalır.';

  /// Mesajda geçen terimleri açıklar; terim yoksa RIR + MLI.
  CoachReply explainTerms(String message) {
    final text = normalizeTurkish(message);
    final tokens = text.split(' ');
    bool has(String key) => tokens.any((t) => t.startsWith(key));
    final parts = <String>[
      if (has('rir')) _rirText,
      if (has('mli')) _mliText,
      if (has('mev')) _mevText,
      if (has('mrv') || has('doyum')) _mrvText,
      if (has('toparlan') || has('recovery')) _recoveryText,
      if (text.contains('agri') || has('doms')) _sorenessText,
    ];
    if (parts.isEmpty) parts.addAll([_rirText, _mliText]);
    return CoachReply(
      intent: CoachIntent.terms,
      text: parts.join('\n\n'),
      suggestions: const ['MEV ve MRV nedir?', 'Toparlanma oranım neden %0 değil?'],
    );
  }

  // ─── Selam & yedek ───────────────────────────────────────────────────────

  CoachReply _greeting() => const CoachReply(
        intent: CoachIntent.greeting,
        text: 'Merhaba! Ben koç asistanın. Canlı toparlanma verini ve 80 '
            'hareketlik kataloğu kullanarak sana bugün ne çalışacağını, nasıl '
            'başlayacağını ve terimlerin ne anlama geldiğini anlatabilirim.',
        suggestions: kCoachQuickQuestions,
      );

  /// Anlaşılamayan mesajlar için nazik yönlendirme.
  CoachReply fallback() => const CoachReply(
        intent: CoachIntent.fallback,
        text: 'Bunu tam anlayamadım ama yardımcı olmak isterim. Şu konularda '
            'sana yol gösterebilirim:\n\n'
            '• Bugün hangi bölgenin dinlenmiş olduğu ve ne çalışman gerektiği\n'
            '• Sıfırdan, evde ekipmansız başlangıç programı\n'
            '• Göğüs, sırt, omuz, kol, bacak ve karın için hareket önerileri\n'
            '• RIR, MLI, MEV, MRV, toparlanma ve kas ağrısı gibi terimler\n\n'
            'Aşağıdaki sorulardan birine dokunarak başlayabilirsin.',
        suggestions: kCoachQuickQuestions,
      );
}

/// Toparlanma açıklamasında kullanılan en yorgun kompartıman özeti.
class _WorstCompartment {
  const _WorstCompartment({
    required this.compartment,
    required this.percent,
    required this.fatigue,
    required this.hoursLeft,
  });

  final MuscleCompartment compartment;
  final int percent;
  final double fatigue;
  final double hoursLeft;
}
