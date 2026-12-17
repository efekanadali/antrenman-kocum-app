// lib/domain/models/user_training_profile.dart
//
// Seviye Testi & Akıllı Program Öneri akışının kalıcı kullanıcı profili.
// Yerelde `SharedPreferences` içinde JSON olarak saklanır.

/// Antrenman ortamı / erişilebilen ekipman.
enum TrainingEnvironment {
  /// Ev — ekipmansız (yalnızca zemin, duvar, masa / sandalye).
  homeNoEquipment,

  /// Ev — temel ekipman (barfiks barı, paralel / dips, dambıl, ab wheel).
  homeBasic,

  /// Spor salonu (tüm makine, kablo ve serbest ağırlıklar).
  gym,
}

/// Ana antrenman hedefi.
enum TrainingGoal {
  /// Kas Gelişimi: 8–12 tekrar, orta dinlenme.
  hypertrophy,

  /// Güç & Beceri: düşük tekrar, uzun dinlenme.
  strengthSkill,

  /// Genel Fitlik: 12–15 tekrar, kısa dinlenme.
  generalFitness,
}

/// 6 kademeli sporcu rütbesi (bölgesel ve genel). Sıra anlamlıdır: index
/// arttıkça rütbe yükselir. Hareketlerin kendi 3 seviyeli zorluk etiketine
/// ([ExerciseLevel]) dokunmaz; havuz eşlemesi program oluşturucudadır.
enum AthleteRank {
  /// Çaylak (Bronz).
  rookie,

  /// Gelişen (Gümüş).
  rising,

  /// Orta (Zümrüt).
  intermediate,

  /// Yetkin (Safir).
  proficient,

  /// İleri (Ametist).
  advanced,

  /// Elit (Altın).
  elite,
}

/// Eski 4 kademeli kayıtlardaki (`beginner/intermediate/advanced/elite`)
/// rütbe adlarını ve index'lerini 6 kademeye çevirir; tanınmayan değer
/// Çaylak'a düşer.
AthleteRank athleteRankFromJson(Object? raw) {
  if (raw is String) {
    for (final rank in AthleteRank.values) {
      if (rank.name == raw) return rank;
    }
    if (raw == 'beginner') return AthleteRank.rookie;
  }
  if (raw is num) {
    const legacy = [
      AthleteRank.rookie,
      AthleteRank.intermediate,
      AthleteRank.advanced,
      AthleteRank.elite,
    ];
    final i = raw.toInt();
    if (i >= 0 && i < legacy.length) return legacy[i];
  }
  return AthleteRank.rookie;
}

extension TrainingEnvironmentLabel on TrainingEnvironment {
  String get label => switch (this) {
    TrainingEnvironment.homeNoEquipment => 'Ev - Ekipmansız',
    TrainingEnvironment.homeBasic => 'Ev - Temel Ekipman',
    TrainingEnvironment.gym => 'Spor Salonu',
  };

  /// Çiplerde kullanılan kısa ad.
  String get shortLabel => switch (this) {
    TrainingEnvironment.homeNoEquipment => 'Ekipmansız',
    TrainingEnvironment.homeBasic => 'Temel Set',
    TrainingEnvironment.gym => 'Spor Salonu',
  };
}

extension TrainingGoalLabel on TrainingGoal {
  String get label => switch (this) {
    TrainingGoal.hypertrophy => 'Kas Gelişimi',
    TrainingGoal.strengthSkill => 'Güç & Beceri',
    TrainingGoal.generalFitness => 'Genel Fitlik',
  };

  String get hint => switch (this) {
    TrainingGoal.hypertrophy => '8–12 tekrar',
    TrainingGoal.strengthSkill => 'Düşük tekrar',
    TrainingGoal.generalFitness => '12–15 tekrar',
  };
}

extension AthleteRankLabel on AthleteRank {
  String get label => switch (this) {
    AthleteRank.rookie => 'Çaylak',
    AthleteRank.rising => 'Gelişen',
    AthleteRank.intermediate => 'Orta',
    AthleteRank.proficient => 'Yetkin',
    AthleteRank.advanced => 'İleri',
    AthleteRank.elite => 'Elit',
  };

  /// Bir üst rütbe; Elit'te `null`.
  AthleteRank? get next => index + 1 < AthleteRank.values.length
      ? AthleteRank.values[index + 1]
      : null;
}

/// Güncel rütbe ölçeği (kademe sayısı). Eski kayıtlarda alan yoktur (4).
const int kAthleteRankScale = 6;

/// Desteklenen haftalık antrenman günü sayıları.
const List<int> kTrainingDaysOptions = [2, 3, 4, 5];

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

int? _intOrNull(Object? raw) => raw is num ? raw.toInt() : null;

class UserTrainingProfile {
  const UserTrainingProfile({
    required this.environment,
    required this.daysPerWeek,
    required this.goal,
    required this.pushLevel,
    required this.pullLevel,
    required this.coreLegsLevel,
    required this.overallRank,
    this.lastTestedAt,
    this.pushUpReps,
    this.pullUpReps,
    this.plankSeconds,
    this.rankScale = kAthleteRankScale,
  }) : assert(daysPerWeek >= 2 && daysPerWeek <= 5);

  final TrainingEnvironment environment;

  /// 2 | 3 | 4 | 5
  final int daysPerWeek;
  final TrainingGoal goal;
  final AthleteRank pushLevel;
  final AthleteRank pullLevel;
  final AthleteRank coreLegsLevel;
  final AthleteRank overallRank;
  final DateTime? lastTestedAt;

  /// Mini test girdileri ("Testi Yenile"de ön doldurma için). Seviye elle
  /// seçildiyse `null`.
  final int? pushUpReps;
  final int? pullUpReps;
  final int? plankSeconds;

  /// Kaydın yazıldığı rütbe ölçeği; [kAthleteRankScale]'den küçükse eski
  /// 4 kademeli kayıttır ve test değerleri varsa yeniden derecelendirilir.
  final int rankScale;

  bool get isLegacyRankScale => rankScale < kAthleteRankScale;

  /// Seviye mini testle değil "Seviyemi kendim seçeyim" ile mi belirlendi?
  bool get hasSelfSelectedLevel =>
      pushUpReps == null && pullUpReps == null && plankSeconds == null;

  UserTrainingProfile copyWith({
    TrainingEnvironment? environment,
    int? daysPerWeek,
    TrainingGoal? goal,
    AthleteRank? pushLevel,
    AthleteRank? pullLevel,
    AthleteRank? coreLegsLevel,
    AthleteRank? overallRank,
    DateTime? lastTestedAt,
  }) {
    return UserTrainingProfile(
      environment: environment ?? this.environment,
      daysPerWeek: daysPerWeek ?? this.daysPerWeek,
      goal: goal ?? this.goal,
      pushLevel: pushLevel ?? this.pushLevel,
      pullLevel: pullLevel ?? this.pullLevel,
      coreLegsLevel: coreLegsLevel ?? this.coreLegsLevel,
      overallRank: overallRank ?? this.overallRank,
      lastTestedAt: lastTestedAt ?? this.lastTestedAt,
      pushUpReps: pushUpReps,
      pullUpReps: pullUpReps,
      plankSeconds: plankSeconds,
      rankScale: rankScale,
    );
  }

  Map<String, dynamic> toJson() => {
    'environment': environment.name,
    'daysPerWeek': daysPerWeek,
    'goal': goal.name,
    'pushLevel': pushLevel.name,
    'pullLevel': pullLevel.name,
    'coreLegsLevel': coreLegsLevel.name,
    'overallRank': overallRank.name,
    if (lastTestedAt != null) 'lastTestedAt': lastTestedAt!.toIso8601String(),
    if (pushUpReps != null) 'pushUpReps': pushUpReps,
    if (pullUpReps != null) 'pullUpReps': pullUpReps,
    if (plankSeconds != null) 'plankSeconds': plankSeconds,
    'rankScale': rankScale,
  };

  /// Eksik / bozuk alanları güvenli varsayılanlara düşürür.
  factory UserTrainingProfile.fromJson(Map<String, dynamic> json) {
    final rawDays = _intOrNull(json['daysPerWeek']) ?? 3;
    final rawTested = json['lastTestedAt'];
    return UserTrainingProfile(
      environment: _enumByName(
        TrainingEnvironment.values,
        json['environment'],
        TrainingEnvironment.homeNoEquipment,
      ),
      daysPerWeek: rawDays.clamp(2, 5),
      goal: _enumByName(
        TrainingGoal.values,
        json['goal'],
        TrainingGoal.generalFitness,
      ),
      pushLevel: athleteRankFromJson(json['pushLevel']),
      pullLevel: athleteRankFromJson(json['pullLevel']),
      coreLegsLevel: athleteRankFromJson(json['coreLegsLevel']),
      overallRank: athleteRankFromJson(json['overallRank']),
      lastTestedAt: rawTested is String ? DateTime.tryParse(rawTested) : null,
      pushUpReps: _intOrNull(json['pushUpReps']),
      pullUpReps: _intOrNull(json['pullUpReps']),
      plankSeconds: _intOrNull(json['plankSeconds']),
      rankScale: _intOrNull(json['rankScale']) ?? 4,
    );
  }
}
