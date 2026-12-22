import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/muscle_load_snapshot.dart';
import 'package:path_provider/path_provider.dart';

class WorkoutSummaryEntry {
  WorkoutSummaryEntry({
    required this.date,
    required this.totalLoad,
    required this.muscleLoad,
    required this.duration,
    MuscleLoadSnapshot? load,
    this.schemaVersion = kMuscleDataSchemaVersion,
  }) : load = load ?? MuscleLoadSnapshot.parse(legacyRaw: muscleLoad);

  final DateTime date;
  final double totalLoad;

  /// Eski biçim (bölge / kas anahtarları). Geriye dönük uyumluluk için
  /// yazılmaya devam eder.
  final Map<String, double> muscleLoad;
  final int duration;

  /// Kompartıman + bölge görünümü.
  final MuscleLoadSnapshot load;

  /// Kaydın şema sürümü (alan yoksa 1).
  final int schemaVersion;

  Map<MuscleCompartment, double> get compartmentLoad => load.compartments;

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'totalLoad': totalLoad,
      'muscleLoad': muscleLoad,
      'compartmentLoad': load.compartmentsByKey,
      'schemaVersion': schemaVersion,
      'duration': duration,
    };
  }

  factory WorkoutSummaryEntry.fromJson(Map<String, dynamic> json) {
    final rawMuscleLoad = json['muscleLoad'];
    final parsedMuscleLoad = <String, double>{};

    if (rawMuscleLoad is Map) {
      for (final entry in rawMuscleLoad.entries) {
        final key = entry.key.toString();
        final value = (entry.value as num?)?.toDouble() ?? 0.0;
        parsedMuscleLoad[key] = value;
      }
    }

    return WorkoutSummaryEntry(
      date: DateTime.parse(json['date'] as String),
      totalLoad: (json['totalLoad'] as num?)?.toDouble() ?? 0.0,
      muscleLoad: parsedMuscleLoad,
      duration: (json['duration'] as num?)?.toInt() ?? 0,
      load: MuscleLoadSnapshot.parse(
        compartmentRaw: json['compartmentLoad'],
        legacyRaw: parsedMuscleLoad,
      ),
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }
}

class WorkoutSummaryStorage {
  Future<File> _getFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/workout_summaries.json');
  }

  Future<List<WorkoutSummaryEntry>> loadSummaries() async {
    final file = await _getFile();
    if (!await file.exists()) {
      return [];
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      return [];
    }

    final decoded = jsonDecode(content);
    if (decoded is! List) {
      return [];
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(WorkoutSummaryEntry.fromJson)
        .toList();
  }

  Future<void> saveSummary(WorkoutSummaryEntry entry) async {
    final file = await _getFile();
    final existing = await loadSummaries();
    final updated = [...existing, entry];
    final encoded = jsonEncode(updated.map((item) => item.toJson()).toList());
    await file.writeAsString(encoded);
  }
}

/// Bugün veya dün biten kesintisiz gün serisi; [now] yalnızca testler içindir.
int calculateStreakFromDates(List<DateTime> dates, {DateTime? now}) {
  if (dates.isEmpty) return 0;
  final uniqueDays = dates
      .map((d) => DateTime(d.year, d.month, d.day))
      .toSet()
      .toList()
    ..sort((a, b) => b.compareTo(a));

  // Takvim günüyle geriye gidilir: yaz saati geçişinde gün 24 saat değildir.
  final n = now ?? DateTime.now();
  final yesterday = DateTime(n.year, n.month, n.day - 1);

  final latest = uniqueDays.first;
  if (latest.isBefore(yesterday)) {
    return 0;
  }

  int streak = 0;
  DateTime expectedDate = latest;

  for (final day in uniqueDays) {
    if (day.isAtSameMomentAs(expectedDate)) {
      streak++;
      expectedDate = DateTime(day.year, day.month, day.day - 1);
    } else if (day.isAfter(expectedDate)) {
      continue;
    } else {
      break;
    }
  }

  return streak;
}

int calculateWorkoutStreak(List<WorkoutSummaryEntry> summaries) {
  return calculateStreakFromDates(summaries.map((s) => s.date).toList());
}

/// Yerel ve bulut serisini birleştirir.
///
/// Bulutta saklanan seri yalnızca bir "anlık değerdir": son antrenman dünden
/// eskiyse seri kopmuştur ve bulut değeri artık geçerli değildir. Bu yüzden
/// bulut serisi yalnız buluttaki son antrenman bugün veya dün ise yerel
/// seriyle `max` olarak birleştirilir; aksi halde yalnızca yerel seri (ölü
/// seride 0) kullanılır. Bulutta tarih yoksa (eski kayıt) bulut değeri yalnız
/// yerel son antrenman canlıysa ya da hiç tarih bilgisi yoksa kabul edilir.
int resolveEffectiveStreak({
  int? localStreak,
  required int cloudStreak,
  DateTime? localLastWorkoutDate,
  DateTime? cloudLastWorkoutDate,
  DateTime? now,
}) {
  final local = localStreak ?? 0;
  final n = now ?? DateTime.now();
  final yesterday =
      DateTime(n.year, n.month, n.day).subtract(const Duration(days: 1));
  bool alive(DateTime d) =>
      !DateTime(d.year, d.month, d.day).isBefore(yesterday);

  final bool cloudValid;
  if (cloudLastWorkoutDate != null) {
    cloudValid = alive(cloudLastWorkoutDate);
  } else if (localLastWorkoutDate != null) {
    cloudValid = alive(localLastWorkoutDate);
  } else {
    cloudValid = true;
  }
  if (!cloudValid) return local;
  return local > cloudStreak ? local : cloudStreak;
}
