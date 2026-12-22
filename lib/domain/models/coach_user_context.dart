// lib/domain/models/coach_user_context.dart
//
// Koç Asistanı'nın kullanıcı hakkında bildiği her şey: ad, rütbe ve test
// değerleri, antrenman tercihleri, aktif program, vücut ölçüleri, antrenman
// geçmişi ve canlı toparlanma. Çevrimdışı yanıtlar bu bağlamla
// kişiselleştirilir; [CoachUserContext.toSystemPrompt] ileride bir dil modeli
// bağlandığında doğrudan system prompt'a eklenecek metni üretir.

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/user_training_profile.dart';

/// Aktif programın bir günü: ad, hareket sayısı, ilk hareket ve kas payları.
class CoachProgramDaySummary {
  const CoachProgramDaySummary({
    required this.name,
    required this.exerciseCount,
    this.firstExercise,
    this.compartmentShares = const {},
  });

  final String name;
  final int exerciseCount;

  /// "Standard Pull-up: 3 set × 10 tekrar"; gün boşsa `null`.
  final String? firstExercise;

  /// Günün set sayısıyla ağırlıklı kompartıman payları (toplam 1.00).
  final Map<MuscleCompartment, double> compartmentShares;
}

/// Aktif haftalık programın özeti.
class CoachProgramSummary {
  const CoachProgramSummary({required this.name, required this.days});

  final String name;
  final List<CoachProgramDaySummary> days;

  int get totalExercises =>
      days.fold<int>(0, (sum, d) => sum + d.exerciseCount);

  /// "Push Günü (5 hareket), Pull Günü (4 hareket)".
  String get daysLine => days
      .map((d) => '${d.name} (${d.exerciseCount} hareket)')
      .join(', ');
}

/// Koç Asistanı'nın kullanıcıya dair tüm bağlamı. Bilinmeyen alanlar `null`
/// (ya da boş) kalır; özet yalnızca bilinen bilgileri yazar.
class CoachUserContext {
  const CoachUserContext({
    required this.displayName,
    this.trainingProfile,
    this.activeProgram,
    this.programCount = 0,
    this.heightCm,
    this.weightKg,
    this.streakDays = 0,
    this.totalWorkouts = 0,
    this.lastWorkoutAt,
    this.lastWorkoutMli,
    this.weeklyWorkouts = 0,
    this.weeklyMli = 0,
    this.nextDay,
    this.trainedToday = false,
    this.weekPlanDone = false,
    this.regionReadiness = const {},
    this.compartmentReadiness = const {},
    this.hasRecoveryData = false,
  });

  /// Hitap için tam ad (asla boş değil; varsayılan "Sporcu").
  final String displayName;

  /// Seviye testi kaydı: rütbe, bölgesel seviyeler, test değerleri, ortam,
  /// haftalık gün ve hedef. Test yapılmadıysa `null`.
  final UserTrainingProfile? trainingProfile;

  /// En yeni (aktif) program; hiç program yoksa `null`.
  final CoachProgramSummary? activeProgram;

  /// Kayıtlı toplam program sayısı.
  final int programCount;

  final double? heightCm;
  final double? weightKg;

  /// Arka arkaya antrenman yapılan gün sayısı.
  final int streakDays;
  final int totalWorkouts;
  final DateTime? lastWorkoutAt;

  /// Son antrenmanın toplam MLI iş yükü.
  final double? lastWorkoutMli;

  /// Son 7 gündeki antrenman sayısı ve toplam MLI.
  final int weeklyWorkouts;
  final double weeklyMli;

  /// Ana Sayfa'daki "Antrenmana Başla"nın açacağı program günü.
  final CoachProgramDaySummary? nextDay;

  /// Bugün en az bir seans tamamlandı.
  final bool trainedToday;

  /// Haftalık program günleri bugünden önce bitti (bugün dinlenme günü).
  final bool weekPlanDone;

  /// 6 ana bölgenin canlı toparlanma yüzdesi (0–100).
  final Map<MuscleRegion, int> regionReadiness;

  /// 18 kompartımanın canlı toparlanma yüzdesi (0–100; kayıt yoksa 100).
  final Map<MuscleCompartment, int> compartmentReadiness;

  /// Toparlanma modelinde kayıtlı yük var mı.
  final bool hasRecoveryData;

  /// Selamlamalar için ilk ad.
  String get firstName {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    return parts.first.isEmpty ? displayName : parts.first;
  }

  AthleteRank? get rank => trainingProfile?.overallRank;
  TrainingEnvironment? get environment => trainingProfile?.environment;
  TrainingGoal? get goal => trainingProfile?.goal;

  /// Ekipmansız evde çalışan kullanıcı (vücut ağırlığı hareketleri).
  bool get trainsWithoutEquipment =>
      environment == TrainingEnvironment.homeNoEquipment;

  /// Evde çalışan kullanıcı (ekipmansız ya da temel set).
  bool get trainsAtHome =>
      environment == TrainingEnvironment.homeNoEquipment ||
      environment == TrainingEnvironment.homeBasic;

  /// Vücut kitle indeksi (boy ve kilo biliniyorsa).
  double? get bmi {
    final h = heightCm;
    final w = weightKg;
    if (h == null || w == null || h <= 0 || w <= 0) return null;
    final m = h / 100;
    return w / (m * m);
  }

  /// Toparlanma eşiğini ([threshold], %) geçen ve geçmeyen bölgeler.
  List<MuscleRegion> readyRegions({int threshold = 80}) => [
        for (final r in MuscleRegion.values)
          if ((regionReadiness[r] ?? 100) >= threshold) r,
      ];

  List<MuscleRegion> recoveringRegions({int threshold = 80}) => [
        for (final r in MuscleRegion.values)
          if ((regionReadiness[r] ?? 100) < threshold) r,
      ];

  /// [day] gününün ana bölgeleri (yük payı en az %15, çoktan aza) ve
  /// hazırlıkları. Hazırlık, bölgenin o gün gerçekten çalışan
  /// kompartımanlarının en düşüğüdür: çekiş gününde yorgun bir bel, dinlenmiş
  /// kanatları "hazır değil" göstermez.
  List<({MuscleRegion region, int percent})> dayReadiness(
    CoachProgramDaySummary day,
  ) {
    final totals = <MuscleRegion, double>{};
    day.compartmentShares.forEach((c, w) {
      totals[c.region] = (totals[c.region] ?? 0) + w;
    });
    final main = totals.entries.where((e) => e.value >= 0.15).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final MapEntry(key: region, value: total) in main)
        (
          region: region,
          percent: [
            for (final c in region.compartments)
              if ((day.compartmentShares[c] ?? 0) >= total * 0.2)
                compartmentReadiness[c] ?? 100,
          ].fold(100, (a, b) => a < b ? a : b),
        ),
    ];
  }

  static String _num(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.${d.year}';

  /// "Bugün", "Dün", "3 gün önce".
  static String relativeDay(DateTime date, DateTime now) {
    final a = DateTime(date.year, date.month, date.day);
    final b = DateTime(now.year, now.month, now.day);
    final days = b.difference(a).inDays;
    if (days <= 0) return 'Bugün';
    if (days == 1) return 'Dün';
    return '$days gün önce';
  }

  /// Bilinen her bilgi için bir satır (madde imsiz). Koç yanıtlarında ve
  /// system prompt'ta aynı satırlar kullanılır.
  List<String> summaryLines(DateTime now) {
    final lines = <String>['Ad: $displayName'];
    final p = trainingProfile;
    if (p == null) {
      lines.add('Seviye testi: henüz yapılmadı');
    } else {
      lines.add(
        'Sporcu rütbesi: ${p.overallRank.label} '
        '(${p.overallRank.index + 1}. kademe / $kAthleteRankScale)',
      );
      final push = p.pushUpReps != null ? ', ${p.pushUpReps} şınav' : '';
      final pull = p.pullUpReps != null ? ', ${p.pullUpReps} barfiks' : '';
      final plank = p.plankSeconds != null ? ', ${p.plankSeconds} sn' : '';
      lines.add(
        'Bölgesel seviyeler: İtiş ${p.pushLevel.label}$push · '
        'Çekiş ${p.pullLevel.label}$pull · '
        'Plank ${p.coreLegsLevel.label}$plank',
      );
      final tested = p.lastTestedAt;
      if (tested != null) lines.add('Son test: ${_date(tested)}');
      lines.add('Antrenman ortamı: ${p.environment.label}');
      lines.add('Haftalık gün: ${p.daysPerWeek}');
      lines.add('Ana hedef: ${p.goal.label} (${p.goal.hint})');
    }

    final program = activeProgram;
    if (program == null) {
      lines.add('Aktif program: yok');
    } else {
      lines.add(
        'Aktif program: ${program.name} · ${program.days.length} gün, '
        '${program.totalExercises} hareket',
      );
      if (program.days.isNotEmpty) {
        lines.add('Program günleri: ${program.daysLine}');
      }
      final next = nextDay;
      if (next != null) {
        final status = trainedToday
            ? 'bugün antrenman yapıldı'
            : weekPlanDone
                ? 'haftalık plan bitti, bugün dinlenme günü'
                : 'bugün';
        final muscles = dayReadiness(next)
            .map((r) => '${r.region.label} %${r.percent}')
            .join(', ');
        lines.add('Sıradaki program günü: ${next.name} ($status)'
            '${muscles.isEmpty ? '' : ' · $muscles hazır'}'
            '${next.firstExercise == null ? '' : ' · ilk hareket ${next.firstExercise}'}');
      }
    }

    final body = [
      if (heightCm != null) 'Boy ${_num(heightCm!)} cm',
      if (weightKg != null) 'Kilo ${_num(weightKg!)} kg',
      if (bmi != null) 'VKİ ${bmi!.toStringAsFixed(1)}',
    ];
    if (body.isNotEmpty) lines.add('Vücut: ${body.join(' · ')}');

    lines.add(
      'Antrenman geçmişi: toplam $totalWorkouts antrenman, '
      '$streakDays günlük seri, son 7 günde $weeklyWorkouts antrenman',
    );
    final last = lastWorkoutAt;
    if (last != null) {
      final mli = lastWorkoutMli != null && lastWorkoutMli! > 0
          ? ' (MLI ${lastWorkoutMli!.toStringAsFixed(0)})'
          : '';
      lines.add('Son antrenman: ${relativeDay(last, now)}$mli');
    }
    if (weeklyMli > 0) {
      lines.add('Haftalık kas yükü: MLI ${weeklyMli.toStringAsFixed(0)}');
    }

    if (!hasRecoveryData) {
      lines.add('Kas toparlanması: kayıtlı yük yok, tüm bölgeler hazır');
    } else {
      final parts = [
        for (final r in MuscleRegion.values)
          '${r.label} %${regionReadiness[r] ?? 100}',
      ];
      lines.add('Kas toparlanması: ${parts.join(' · ')}');
    }
    return lines;
  }

  /// Sohbette gösterilen madde işaretli özet.
  String toSummary(DateTime now) =>
      summaryLines(now).map((l) => '• $l').join('\n');

  /// Bir dil modeline gönderilecek system prompt. Bugün çevrimdışı motor
  /// kullanıldığı için yalnızca hazırlanır; içerik [summaryLines] ile aynıdır.
  String toSystemPrompt(DateTime now) {
    final buffer = StringBuffer()
      ..writeln(
        'Sen AntrenmanKoçum uygulamasının Türkçe konuşan biyomekanik koç '
        'asistanısın. Kullanıcıya adıyla ($firstName) hitap et; yanıtlarını '
        'aşağıdaki kullanıcı bağlamına, rütbesine, ortamına ve hedefine göre '
        'kişiselleştir. Toparlanma %80 ve üstü "Antrenmana Hazır" sayılır.',
      )
      ..writeln()
      ..writeln('YANIT BİÇİMİ')
      ..writeln('1. İlk satır tek cümlelik net karar ya da öneri olsun; '
          'yüzde veriyorsan aşağıdaki bağlamdan al. Örnek: "Bugün sırtın '
          '%85 hazır, çekiş seansına doğrudan girebilirsin."')
      ..writeln('2. Ardından en fazla 3 kısa madde yaz: önce somut ilk '
          'adım, sonra gerekçe.')
      ..writeln('3. Selamlama, giriş, soruyu tekrarlama ve genel motivasyon '
          'cümlesi yazma; seçimi kullanıcıya bırakma, sen karar ver.')
      ..writeln('4. Bugün için öneride sıradaki program gününü, o günün '
          'kaslarının toparlanmasını ve rütbeyi esas al. %50 altındaki kası '
          'çalıştırma; %50–79 arasında yükü hafiflet.')
      ..writeln('5. Ağrıda o bölgeyi çalıştırma; keskin, eklemde ya da '
          'geçmeyen ağrıda sağlık uzmanına yönlendir.')
      ..writeln()
      ..writeln('KULLANICI BAĞLAMI')
      ..write(toSummary(now));
    return buffer.toString();
  }
}
