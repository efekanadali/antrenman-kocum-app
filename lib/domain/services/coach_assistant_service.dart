// lib/domain/services/coach_assistant_service.dart
//
// Bağlam duyarlı biyomekanik koç asistanı: tamamen çevrimdışı, kural tabanlı
// Türkçe niyet eşleştirme. Yanıtlar uygulamanın canlı verisinden (18
// kompartımanlı toparlanma durumu + 80 hareketlik katalog) üretilir; harici
// API / internet bağımlılığı yoktur.

import 'package:calisthenics_app/core/utils/exercise_unit.dart';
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

  /// "Omzum ağrıyor", "dizim ağrıyor" → o bölgeyi dinlendirme kararı.
  pain,

  /// "Barfikste takıldım" → ilerleme önerisi.
  plateau,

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

/// Asistanın tek yanıtı: önce tek cümlelik karar, ardından en fazla
/// [kCoachMaxPoints] kısa gerekçe / aksiyon maddesi.
class CoachReply {
  const CoachReply({
    required this.intent,
    required this.decision,
    this.points = const [],
    this.exercises = const [],
    this.regions = const [],
    this.action,
    this.suggestions = const [],
  });

  final CoachIntent intent;

  /// Tek cümlelik net karar / öneri.
  final String decision;

  /// Kısa gerekçe ve aksiyonlar; varsa ilk adım başta.
  final List<String> points;
  final List<CoachExerciseSuggestion> exercises;
  final List<CoachRegionReadiness> regions;
  final CoachActionType? action;

  /// Yanıtın altında gösterilecek öneri çipleri.
  final List<String> suggestions;

  /// Düz metin görünümü: karar, boş satır, `• ` maddeleri.
  String get text => points.isEmpty
      ? decision
      : '$decision\n\n${points.map((p) => '• $p').join('\n')}';
}

/// Bir yanıttaki en fazla madde sayısı.
const int kCoachMaxPoints = 3;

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
    MuscleRegion.shoulders: ['omuz', 'omz', 'deltoid'],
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
        return _recoveryExplanation(recovery, now, user);
      case CoachIntent.recoveryToday:
        final plan = _todayFromPlan(user);
        return plan ?? recoveryToday(recovery, now, user: user);
      case CoachIntent.beginnerProgram:
        return beginnerProgram(
          atHome: mentionsHome || (user?.trainsAtHome ?? false),
          user: user,
        );
      case CoachIntent.regionExercises:
        final region = detectRegion(message)!;
        return regionExercises(
          region,
          percent: regionReadiness(recovery, now)
              .firstWhere((r) => r.region == region)
              .percent,
          bodyweightOnly:
              mentionsHome || (user?.trainsWithoutEquipment ?? false),
          user: user,
        );
      case CoachIntent.pain:
        return _painReply(
          detectRegion(message),
          _painJoint(tokens),
          recovery,
          now,
          user,
        );
      case CoachIntent.plateau:
        return _plateauReply(text, user);
      case CoachIntent.terms:
        return explainTerms(message, user: user);
      case CoachIntent.profileSummary:
        return profileSummary(user);
      case CoachIntent.greeting:
        return user == null ? _greeting() : personalGreeting(user);
      case CoachIntent.fallback:
        return fallback();
    }
  }

  // ─── Kişiselleştirme ─────────────────────────────────────────────────────

  /// Kararı kullanıcının adıyla başlatır: "Efekan, bugün …".
  static String _address(CoachUserContext? user, String decision) {
    if (user == null) return decision;
    final first = decision[0] == 'İ' ? 'i' : decision[0].toLowerCase();
    return '${user.firstName}, $first${decision.substring(1)}';
  }

  /// Bölgenin iyelikli adı ("sırtın %85 hazır").
  static String _your(MuscleRegion region) => switch (region) {
        MuscleRegion.chest => 'göğsün',
        MuscleRegion.back => 'sırtın',
        MuscleRegion.shoulders => 'omuzların',
        MuscleRegion.arms => 'kolların',
        MuscleRegion.core => 'karnın',
        MuscleRegion.legs => 'bacakların',
      };

  /// İyelikli adın belirtme hâli ("sırtını").
  static String _yourAcc(MuscleRegion region) =>
      '${_your(region)}${region == MuscleRegion.chest ? 'ü' : 'ı'}';

  static String _capitalize(String s) =>
      (s[0] == 'i' ? 'İ' : s[0].toUpperCase()) + s.substring(1);

  static String _percentList(
    Iterable<({MuscleRegion region, int percent})> items,
  ) =>
      items.map((r) => '${r.region.label} %${r.percent}').join(' · ');

  /// Rütbeye göre set başına yedekte bırakılacak tekrar.
  static String _targetRir(CoachUserContext? user) =>
      (user?.rank?.index ?? 0) > AthleteRank.rising.index ? '1–2' : '2–3';

  static String _effortPoint(CoachUserContext user) {
    final rank = user.rank;
    return '${rank == null ? 'Her' : '${rank.label} rütbesi için her'} sette '
        'RIR ${_targetRir(user)} bırak.';
  }

  /// Aktif programı olan kullanıcı için bugünün kararı: sıradaki günü yap,
  /// hafiflet, değiştir ya da dinlen. Program günü yoksa `null`.
  ({String decision, List<String> points})? _todayVerdict(
    CoachUserContext? user,
  ) {
    final day = user?.nextDay;
    if (user == null || day == null) return null;
    final readiness = user.dayReadiness(day);
    if (day.exerciseCount == 0 || readiness.isEmpty) {
      return (
        decision: 'Önce ${day.name} gününe hareket ekle, sıradaki antrenman '
            'günün boş.',
        points: const ['İlk adım: Program sekmesinde günü açıp hareket seç.'],
      );
    }
    final muscles = 'Günün kasları: ${_percentList(readiness)} hazır.';
    final firstStep = 'İlk adım: ${day.firstExercise}.';
    if (user.trainedToday) {
      return (
        decision: 'Bugünlük dinlen, antrenmanını zaten yaptın.',
        points: ['Sıradaki seansın: ${day.name}.', muscles],
      );
    }
    if (user.weekPlanDone) {
      return (
        decision: 'Bugün dinlen, bu haftaki '
            '${user.activeProgram!.days.length} günlük planını tamamladın.',
        points: [
          'Yine de çalışacaksan sıradaki seansın: ${day.name}.',
          muscles,
        ],
      );
    }

    final weakest =
        readiness.reduce((a, b) => b.percent < a.percent ? b : a);
    switch (RecoveryReadiness.fromPercent(weakest.percent)) {
      case RecoveryReadiness.ready:
        final main = readiness.first;
        return (
          decision: 'Bugün ${_your(main.region)} %${main.percent} hazır, '
              '${day.name} seansına doğrudan girebilirsin.',
          points: [
            firstStep,
            if (readiness.length > 1) muscles,
            _effortPoint(user),
          ],
        );
      case RecoveryReadiness.partial:
        return (
          decision: 'Bugün ${day.name} seansını hafif yap, '
              '${_your(weakest.region)} henüz %${weakest.percent} hazır.',
          points: [
            firstStep,
            'Her hareketten 1 set eksilt ve RIR 3–4\'te bırak.',
            muscles,
          ],
        );
      case RecoveryReadiness.rest:
        // Kasları hazır olan başka bir program günü varsa ona geç.
        for (final other in user.activeProgram?.days ?? const []) {
          final ready = user.dayReadiness(other);
          if (ready.isEmpty ||
              ready.any((r) => r.percent < kCoachRestedThreshold)) {
            continue;
          }
          return (
            decision: 'Bugün ${day.name} yerine ${other.name} seansını yap, '
                '${_your(weakest.region)} yalnızca %${weakest.percent} hazır.',
            points: [
              'İlk adım: ${other.firstExercise}.',
              '${other.name} kasları: ${_percentList(ready)} hazır.',
              _effortPoint(user),
            ],
          );
        }
        return (
          decision: 'Bugün dinlen, ${_your(weakest.region)} yalnızca '
              '%${weakest.percent} hazır.',
          points: [
            'İlk adım: 20–30 dakika hafif yürüyüş ya da esneme.',
            '${day.name} seansını $kCoachReadyLabel '
                '(%$kCoachRestedThreshold+) olunca yap.',
            muscles,
          ],
        );
    }
  }

  CoachReply? _todayFromPlan(CoachUserContext? user) {
    final verdict = _todayVerdict(user);
    if (verdict == null) return null;
    return CoachReply(
      intent: CoachIntent.recoveryToday,
      decision: _address(user, verdict.decision),
      points: verdict.points,
      suggestions: const [
        'Toparlanma oranım neden %0 değil?',
        'RIR ve MLI nedir?',
      ],
    );
  }

  /// Kullanıcının adıyla açılış / selam yanıtı: selamın hemen ardından
  /// bugünün kararı. Metin her zaman "ben koç asistanın" ifadesini içerir.
  /// Açılış mesajında hızlı sorular ekranın üstünde durduğu için
  /// [withSuggestions] `false` verilir.
  CoachReply personalGreeting(
    CoachUserContext user, {
    bool withSuggestions = true,
  }) {
    final profile = user.trainingProfile;
    final program = user.activeProgram;
    final verdict = _todayVerdict(user);
    return CoachReply(
      intent: CoachIntent.greeting,
      decision: 'Merhaba ${user.firstName}, ben koç asistanın. '
          '${verdict?.decision ?? 'Bugün ne çalışacağını sor, net bir öneri vereyim.'}',
      points: [
        if (profile == null)
          'Seviye testini yaparsan önerilerimi rütbene göre veririm.'
        else
          '${profile.overallRank.label} rütbesindesin; '
              '${_whereLabel(profile.environment)} haftada '
              '${profile.daysPerWeek} gün '
              '${profile.goal.label.toLowerCase()} hedefiyle çalışıyorsun.',
        if (program != null) 'Aktif programın: ${program.name}.',
      ],
      suggestions: withSuggestions ? kCoachQuickQuestions : const [],
    );
  }

  /// "Beni tanıyor musun?" yanıtı: sıradaki adım ve bağlamın kısa özeti.
  CoachReply profileSummary(CoachUserContext? user) {
    const suggestions = [
      'Bugün hangi bölgeyi çalışmalıyım?',
      'RIR ve MLI nedir?',
    ];
    final profile = user?.trainingProfile;
    if (user == null || profile == null) {
      return CoachReply(
        intent: CoachIntent.profileSummary,
        decision: _address(
          user,
          'Önce Profil sekmesinden seviye testini yap, rütbeni henüz '
          'bilmiyorum.',
        ),
        points: [
          'Test sonucuna göre rütben belirlenir ve sana özel program kurulur.',
          if (user != null)
            'Şu ana kadar ${user.totalWorkouts} antrenmanın kayıtlı.',
        ],
        suggestions: suggestions,
      );
    }
    final program = user.activeProgram;
    final next = user.nextDay;
    return CoachReply(
      intent: CoachIntent.profileSummary,
      decision: '${user.firstName}, ${profile.overallRank.label} '
          'rütbesindesin; '
          '${program == null ? 'şimdi "Bana Özel Program Oluştur" ile haftalık planını kur' : next == null ? 'şimdi programına antrenman günü ekle' : 'sıradaki antrenmanın ${next.name}'}.',
      points: [
        'Seviyen: İtiş ${profile.pushLevel.label} · Çekiş '
            '${profile.pullLevel.label} · Plank ${profile.coreLegsLevel.label}.',
        'Planın: ${profile.environment.label}, haftada ${profile.daysPerWeek} '
            'gün, ${profile.goal.label}'
            '${program == null ? '' : '; ${program.name}: ${program.daysLine}'}.',
        'Geçmişin: ${user.totalWorkouts} antrenman, ${user.streakDays} günlük '
            'seri, son 7 günde MLI ${user.weeklyMli.round()}.',
      ],
      suggestions: suggestions,
    );
  }

  /// Cümle içi ortam ifadesi ("evde ekipmansız", "spor salonunda").
  static String _whereLabel(TrainingEnvironment env) => switch (env) {
        TrainingEnvironment.homeNoEquipment => 'evde ekipmansız',
        TrainingEnvironment.homeBasic => 'evde temel setle',
        TrainingEnvironment.gym => 'spor salonunda',
      };

  // ─── Ağrı & takılma ──────────────────────────────────────────────────────

  /// Ağrı mesajındaki eklem / bel sözcüğü, belirtme hâliyle (yoksa `null`).
  static String? _painJoint(List<String> tokens) {
    const joints = {
      'diz': 'dizini',
      'bileg': 'bileğini',
      'bilek': 'bileğini',
      'dirse': 'dirseğini',
      'boyn': 'boynunu',
      'boyun': 'boynunu',
      'belim': 'belini',
    };
    for (final t in tokens) {
      if (t == 'bel') return 'belini'; // "belki" eşleşmesin
      for (final MapEntry(key: stem, value: label) in joints.entries) {
        if (t.startsWith(stem)) return label;
      }
    }
    return null;
  }

  CoachReply _painReply(
    MuscleRegion? region,
    String? joint,
    MuscleRecoveryState recovery,
    DateTime now,
    CoachUserContext? user,
  ) {
    final others = [
      for (final r in regionReadiness(recovery, now))
        if (r.region != region && r.percent >= kCoachRestedThreshold)
          r.region.label.toLowerCase(),
    ];
    return CoachReply(
      intent: CoachIntent.pain,
      decision: _address(
        user,
        'Bugün ${joint ?? _yourAcc(region!)} zorlama, ağrı geçene kadar '
        'dinlendir.',
      ),
      points: [
        // Eklem ağrısında hangi bölgenin güvenli olduğu bilinemez.
        joint == null && others.isNotEmpty
            ? 'İlk adım: ağrıyı artıran hareketleri bırak; ağrı yapmıyorsa '
                'hazır bölgelerinle devam et (${others.take(3).join(', ')}).'
            : 'İlk adım: ağrıyı artıran hareketleri bugün tamamen bırak.',
        'Antrenmandan 24–72 saat sonra gelen yaygın, hafif kas ağrısı (DOMS) '
            'normaldir.',
        region == MuscleRegion.chest && joint == null
            ? 'Göğüste baskı, nefes darlığı ya da kola yayılan ağrı varsa '
                'hemen 112\'yi ara.'
            : 'Keskin, eklemde ya da birkaç günde geçmeyen ağrıda doktora '
                'veya fizyoterapiste görün.',
      ],
      suggestions: const ['Bugün hangi bölgeyi çalışmalıyım?'],
    );
  }

  CoachReply _plateauReply(String text, CoachUserContext? user) {
    final profile = user?.trainingProfile;
    final (where, best, easier) = text.contains('barfiks') ||
            text.contains('pull up')
        ? ('barfikste', profile?.pullUpReps, 'negatif barfiks')
        : text.contains('sinav') || text.contains('push up')
            ? ('şınavda', profile?.pushUpReps, 'eğimli şınav')
            : ('bu harekette', null, 'hareketin bir kolay basamağı');
    // En iyi tekrarın yarısı: tükenişe gitmeden daha çok toplam tekrar.
    final firstStep = best == null
        ? 'İlk adım: en iyi tekrarının yarısıyla 5 set yap.'
        : best < 2
            ? 'İlk adım: 5 set × 3 tekrar $easier yap.'
            : 'İlk adım: 5 set × ${(best / 2).round()} tekrar yap (testteki '
                'en iyin $best).';
    return CoachReply(
      intent: CoachIntent.plateau,
      decision: _address(
        user,
        '${_capitalize(where)} 2–3 hafta tükenişe gitme, set sayısını artır.',
      ),
      points: [
        firstStep,
        'Her hafta toplam tekrarı biraz yükselt, 3. haftanın sonunda '
            'yeniden dene.',
        if (best == null || best >= 2)
          'Son sette form bozulursa $easier ile tamamla.',
      ],
      suggestions: const ['Bugün hangi bölgeyi çalışmalıyım?'],
    );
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
  static const List<String> _painKeys = ['agri', 'sakatl', 'incin'];
  static const List<String> _plateauKeys = [
    'takil',
    'tikan',
    'plato',
    'ilerleyemi',
    'gelisemi',
    'artiramiyor',
    'artmiyor',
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
  /// bölgesel ağrı → takılma → terimler → canlı toparlanma → başlangıç / ev → bölge → genel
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
    if (_hasAny(text, tokens, _painKeys) &&
        (region != null || _painJoint(tokens) != null)) {
      return CoachIntent.pain;
    }
    if (_hasAny(text, tokens, _plateauKeys)) return CoachIntent.plateau;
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

  /// Aktif programı olmayan kullanıcı için "Bugün ne çalışayım?" yanıtı:
  /// tek bir bölge kararı, ilk hareket ve onlara uygun 3 hareket.
  CoachReply recoveryToday(
    MuscleRecoveryState recovery,
    DateTime now, {
    CoachUserContext? user,
  }) {
    final readiness = regionReadiness(recovery, now)
      ..sort((a, b) => b.percent.compareTo(a.percent));
    final rested =
        readiness.where((r) => r.percent >= kCoachRestedThreshold).toList();
    final tired =
        readiness.where((r) => r.percent < kCoachRestedThreshold).toList();
    String list(List<CoachRegionReadiness> items) =>
        items.map((r) => '${r.region.label} %${r.percent}').join(', ');

    final picks = _pickForRested(
      {
        for (final c in MuscleCompartment.values)
          c: compartmentPercent(recovery, c, now),
      },
      count: 3,
      bodyweightOnly: user?.trainsWithoutEquipment ?? false,
    );

    final String decision;
    final List<String> points;
    if (recovery.isEmpty) {
      decision = 'Bugün tam vücut çalış, tüm kasların %100 hazır.';
      points = [
        if (picks.isNotEmpty)
          'İlk adım: ${picks.first.exercise.name} ile başla.',
        'Kayıtlı antrenmanın olmadığı için hiçbir kasında yorgunluk '
            'görünmüyor.',
      ];
    } else if (rested.isEmpty) {
      decision = 'Bugün dinlen, vücudun hâlâ toparlanıyor.';
      points = [
        'İlk adım: 20–30 dakika hafif yürüyüş ya da esneme.',
        'Hiçbir bölgen %$kCoachRestedThreshold eşiğinde değil; en yüksek '
            '${list(readiness.take(1).toList())}.',
        'Yine de çalışacaksan aşağıdaki hareketleri hafif yap.',
      ];
    } else {
      // Karar, bölgesi de hazır olan ilk önerilen harekete dayanır.
      final start = picks.indexWhere(
        (p) => rested.any((r) => r.region == primaryRegion(p.exercise)),
      );
      if (start > 0) picks.insert(0, picks.removeAt(start));
      final target = start < 0
          ? rested.first
          : rested.firstWhere(
              (r) => r.region == primaryRegion(picks.first.exercise),
            );
      decision = 'Bugün ${_yourAcc(target.region)} çalıştır, '
          '%${target.percent} hazır.';
      points = [
        if (start >= 0) 'İlk adım: ${picks.first.exercise.name} ile başla.',
        '$kCoachReadyLabel (%$kCoachRestedThreshold+): ${list(rested)}.',
        if (tired.isNotEmpty)
          'Hâlâ toparlanan: ${list(tired)}; bugün zorlama.',
      ];
    }

    return CoachReply(
      intent: CoachIntent.recoveryToday,
      decision: _address(user, decision),
      points: points,
      // Hepsi %100 iken altı aynı çubuk bilgi taşımaz.
      regions: recovery.isEmpty ? const [] : readiness,
      exercises: picks,
      suggestions: const ['Toparlanma oranım neden %0 değil?', 'RIR ve MLI nedir?'],
    );
  }

  /// Dinlenmiş kompartımanlara en çok, yorgunlara en az yük bindiren 3
  /// hareket; mümkünse farklı ana bölgelerden.
  List<CoachExerciseSuggestion> _pickForRested(
    Map<MuscleCompartment, int> percents, {
    required int count,
    bool bodyweightOnly = false,
  }) {
    final candidates = _catalog.where((e) =>
        (!bodyweightOnly || e.type == ExerciseType.calisthenics) &&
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

  CoachReply _recoveryExplanation(
    MuscleRecoveryState recovery,
    DateTime now,
    CoachUserContext? user,
  ) {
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
    return CoachReply(
      intent: CoachIntent.recoveryExplanation,
      decision: _address(
        user,
        'Kasın ne kadar yorulduysa oran o kadar düşer, her antrenman seni '
        '%0\'a indirmez.',
      ),
      points: [
        'Antrenman biter bitmez oran 100 × (1 − F) olur; F, kasın aldığı '
            'yükün doyum sınırına oranıdır (en fazla 1).',
        worst == null
            ? 'Şu an toparlanan bir kasın yok, hepsi %100 hazır.'
            : 'Senin verin: ${worst.compartment.label} '
                'F = ${worst.fatigue.toStringAsFixed(2)} ile '
                '%${(100 * (1 - worst.fatigue)).round()} seviyesinden başladı, '
                'şimdi %${worst.percent}; tam hazır olmasına yaklaşık '
                '${worst.hoursLeft.ceil()} saat var.',
        '%$kCoachRestedThreshold ve üstü "$kCoachReadyLabel" demektir, o '
            'kası çalışabilirsin.',
      ],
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

  /// Yeni başlayanlar için ekipmansız tam vücut programı. Rütbesi bu plan
  /// için yüksek olan kullanıcı kendi programına yönlendirilir.
  CoachReply beginnerProgram({bool atHome = false, CoachUserContext? user}) {
    const suggestions = [
      'RIR ve MLI nedir?',
      'Bugün hangi bölgeyi çalışmalıyım?',
    ];
    final rank = user?.rank;
    if (user != null && rank != null && rank.index > AthleteRank.rising.index) {
      final program = user.activeProgram;
      return CoachReply(
        intent: CoachIntent.beginnerProgram,
        decision: '${user.firstName}, ${rank.label} rütbesindesin; başlangıç '
            'planı yerine '
            '${program == null ? 'sana özel bir program kur' : 'aktif programınla devam et'}.',
        points: [
          if (user.nextDay?.firstExercise != null)
            'İlk adım: ${user.nextDay!.name}, ${user.nextDay!.firstExercise}.',
          '${program == null ? 'İlk adım' : 'Yeni plan istersen'}: Program '
              'sekmesinde "Bana Özel Program Oluştur"a dokun ve ortamını seç.',
        ],
        suggestions: suggestions,
      );
    }
    final plan = [
      for (final item in kCoachBeginnerPlan)
        if (_byId[item.id] != null)
          '${_byId[item.id]!.name}: ${item.sets} set × ${item.value}'
              '${isTimedExercise(exerciseName: _byId[item.id]!.name, exerciseId: item.id) ? ' sn' : ' tekrar'}',
    ];
    return CoachReply(
      intent: CoachIntent.beginnerProgram,
      decision: _address(
        user,
        '${atHome ? 'Evde haftada' : 'Haftada'} 3 gün, 4 hareketlik '
        'ekipmansız tam vücut programıyla başla.',
      ),
      points: [
        'İlk adım: ${plan.join(' · ')}.',
        'Günler arasında en az bir gün dinlen (Pazartesi, Çarşamba, Cuma).',
        'Her sette RIR 2–3 bırak; kolaylaşınca tekrarı artır.',
      ],
      exercises: beginnerExercises,
      action: CoachActionType.applyBeginnerProgram,
      suggestions: suggestions,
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

  /// [region] için karar ([percent] canlı hazırlığına göre) ve hareketler.
  CoachReply regionExercises(
    MuscleRegion region, {
    required int percent,
    bool bodyweightOnly = false,
    CoachUserContext? user,
  }) {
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
    final your = _capitalize(_your(region));
    final first = exercises.isEmpty ? null : exercises.first.exercise.name;
    final decision = first == null
        ? '$your için uygun bir hareket bulamadım, başka bir bölge dene.'
        : switch (RecoveryReadiness.fromPercent(percent)) {
            RecoveryReadiness.ready =>
              '$your %$percent hazır, bugün $first ile başla.',
            RecoveryReadiness.partial =>
              '$your %$percent hazır, bugün yalnızca hafif çalış.',
            RecoveryReadiness.rest =>
              '$your yalnızca %$percent hazır, bugün dinlendir.',
          };
    final rest = percent < kPartialRecoveryPercent;
    return CoachReply(
      intent: CoachIntent.regionExercises,
      decision: _address(user, decision),
      points: [
        if (first != null) ...[
          rest
              ? 'İlk adım: aşağıdaki hareketleri %$kCoachRestedThreshold '
                  'üstüne çıkınca yap.'
              : 'İlk adım: $first, 3 set, RIR '
                  '${percent < kCoachRestedThreshold ? '3–4' : _targetRir(user)}.',
          if (bodyweightOnly)
            user?.trainsWithoutEquipment ?? false
                ? 'Profilinde ekipmansız çalıştığın için yalnızca vücut '
                    'ağırlığı hareketlerini seçtim.'
                : 'Yalnızca vücut ağırlığı hareketlerini seçtim.',
        ],
      ],
      exercises: exercises,
      suggestions: const ['Bugün hangi bölgeyi çalışmalıyım?'],
    );
  }

  // ─── Terimler ────────────────────────────────────────────────────────────

  /// Terim → (ne yapmalı, tanım).
  static const _mliTerm = (
    advice: 'Her kasın MLI değerini "Optimal" aralıkta tut.',
    definition: 'MLI (Kas Yük İndeksi): bir setin kasa bindirdiği yük; '
        'hareketin zorluğu, ağırlık, tekrar ve RIR birlikte hesaplanır.',
  );
  static const _mevTerm = (
    advice: 'Her kası en az MEV kadar çalıştır, altı gelişim için yetersiz '
        'kalır.',
    definition: 'MEV (Minimum Etkili Hacim): kasın bir antrenmanda alması '
        'gereken en az yük; ulaşınca "Yeterli Çalıştı" görürsün.',
  );
  static const _mrvTerm = (
    advice: 'Doyum sınırını aşma, fazlası yalnızca toparlanmayı uzatır.',
    definition: 'MRV (Maksimum Toparlanabilir Hacim): kasın toparlanabileceği '
        'en fazla yük; aşınca "Aşırı Yük" görürsün.',
  );
  static const _recoveryTerm = (
    advice: '%$kCoachRestedThreshold ve üstü hazır olan kasları çalıştır, '
        'gerisini dinlendir.',
    definition: 'Toparlanma: kasın son yükten sonra ne kadar yenilendiği; '
        'hafif yükte birkaç saat, doyuma kadar yükte 2–3 gün sürer.',
  );
  static const _sorenessTerm = (
    advice: 'Hafif kas ağrısında hafif hareket et, keskin ağrıda dur.',
    definition: 'Kas ağrısı (DOMS): antrenmandan 24–72 saat sonra gelir, '
        'özellikle ilk haftalarda normaldir; eklemde ya da geçmeyen ağrıda '
        'doktora görün.',
  );

  /// Mesajda geçen terimleri açıklar; terim yoksa RIR + MLI. Karar, ilk
  /// terimle ne yapılacağıdır; her terim tek maddedir.
  CoachReply explainTerms(String message, {CoachUserContext? user}) {
    final text = normalizeTurkish(message);
    final tokens = text.split(' ');
    bool has(String key) => tokens.any((t) => t.startsWith(key));
    final rirTerm = (
      advice: 'Her sette RIR ${_targetRir(user)} bırak, tükenişe kadar gitme.',
      definition: 'RIR (Reps in Reserve, yedekte kalan tekrar): set bitince '
          'daha kaç temiz tekrar yapabilirdin; süreli hareketlerde kalan '
          'saniye.',
    );
    final terms = [
      if (has('rir') || has('tukenis')) rirTerm,
      if (has('mli')) _mliTerm,
      if (has('mev')) _mevTerm,
      if (has('mrv') || has('doyum')) _mrvTerm,
      if (has('toparlan') || has('recovery')) _recoveryTerm,
      if (has('agri') || has('doms')) _sorenessTerm,
    ];
    if (terms.isEmpty) terms.addAll([rirTerm, _mliTerm]);
    return CoachReply(
      intent: CoachIntent.terms,
      decision: _address(user, terms.first.advice),
      points: [for (final t in terms.take(kCoachMaxPoints)) t.definition],
      suggestions: const ['MEV ve MRV nedir?', 'Toparlanma oranım neden %0 değil?'],
    );
  }

  // ─── Selam & yedek ───────────────────────────────────────────────────────

  CoachReply _greeting() => const CoachReply(
        intent: CoachIntent.greeting,
        decision: 'Merhaba! Ben koç asistanın. Bugün ne çalışacağını sor, net '
            'bir öneri vereyim.',
        suggestions: kCoachQuickQuestions,
      );

  /// Anlaşılamayan mesajlar için kısa yönlendirme.
  CoachReply fallback() => const CoachReply(
        intent: CoachIntent.fallback,
        decision: 'Bunu tam anlayamadım, aşağıdaki sorulardan birine dokun.',
        points: [
          'Bugün ne çalışacağını ya da göğüs, sırt gibi bir bölgeyi sor.',
          '"Omzum ağrıyor" ya da "Barfikste takıldım" gibi sorununu yaz.',
          'RIR, MLI, MEV, MRV terimlerini sorabilirsin.',
        ],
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
