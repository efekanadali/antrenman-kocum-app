import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calisthenics_app/core/local_storage/workout_summary_storage.dart';
import 'package:calisthenics_app/domain/models/workout_session_summary.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/data/services/exercise_catalog_sync.dart';
import 'package:calisthenics_app/domain/enums/muscle_compartment.dart';
import 'package:calisthenics_app/domain/models/muscle_recovery_state.dart';
import 'package:calisthenics_app/domain/services/recovery_calculator.dart';

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  return FirestoreService(
    firestore: FirebaseFirestore.instance,
    auth: FirebaseAuth.instance,
  );
});

class FirestoreService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  FirestoreService({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _firestore = firestore,
       _auth = auth;

  // Anonim veya mevcut kullanıcı kimliğini al/oluştur
  Future<String> getOrCreateUserId() async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      final userCredential = await _auth.signInAnonymously();
      currentUser = userCredential.user;
    }
    return currentUser!.uid;
  }

  // 1. Antrenman Oturumu Kaydetme (Workout Session & MLI Verisi)
  Future<void> saveWorkoutSession(Map<String, dynamic> sessionData) async {
    try {
      final uid = await getOrCreateUserId();
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('workout_sessions')
          .add({...sessionData, 'syncedAt': FieldValue.serverTimestamp()});

      // Oturum sonrasında kullanıcının streak ve toplam antrenman sayısını güncelle
      await _updateStatsOnSessionSaved(uid, sessionData);
    } catch (_) {
      // Ağ veya Firestore hatalarında UI akışını engellemez
    }
  }

  Future<void> _updateStatsOnSessionSaved(
    String uid,
    Map<String, dynamic> sessionData,
  ) async {
    try {
      final userDocRef = _firestore.collection('users').doc(uid);
      final userDoc = await userDocRef.get();
      final userData = userDoc.data() ?? {};

      final currentTotal = (userData['totalWorkouts'] as num?)?.toInt() ?? 0;
      final newTotal = currentTotal + 1;

      // Tamamlanma tarihini al
      final completedAtRaw = sessionData['completedAt'];
      DateTime sessionDate = DateTime.now();
      if (completedAtRaw is String) {
        sessionDate = DateTime.tryParse(completedAtRaw) ?? DateTime.now();
      }

      // Son oturumlardan streak hesapla
      final recentSessions = await userDocRef
          .collection('workout_sessions')
          .orderBy('completedAt', descending: true)
          .limit(30)
          .get();

      final dates = <DateTime>[sessionDate];
      for (final doc in recentSessions.docs) {
        final dStr = doc.data()['completedAt'];
        if (dStr is String) {
          final parsed = DateTime.tryParse(dStr);
          if (parsed != null) dates.add(parsed);
        }
      }

      final newStreak = calculateStreakFromDates(dates);

      await userDocRef.set({
        'totalWorkouts': newTotal,
        'streak': newStreak,
        'lastWorkoutAt': sessionDate.toIso8601String(),
        'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Sessiz hata yönetimi
    }
  }

  /// Uygulama açılışında veya profil sayfasında streak ve toplam antrenman sayısını senkronize eder
  Future<Map<String, int>> syncUserStreakAndWorkouts({
    int? localTotalWorkouts,
    int? localStreak,
    DateTime? localLastWorkoutDate,
  }) async {
    try {
      final uid = await getOrCreateUserId();
      final userDocRef = _firestore.collection('users').doc(uid);
      final userDoc = await userDocRef.get();
      final userData = userDoc.data() ?? {};

      final cloudTotal = (userData['totalWorkouts'] as num?)?.toInt() ?? 0;
      final cloudStreak = (userData['streak'] as num?)?.toInt() ?? 0;

      // Yerel veya bulut arasındaki en güncel/büyük değerleri koru
      final effectiveTotal = (localTotalWorkouts != null && localTotalWorkouts > cloudTotal)
          ? localTotalWorkouts
          : (cloudTotal > 0 ? cloudTotal : (localTotalWorkouts ?? 0));

      // Seri bir anlık değerdir: buluttaki son antrenman dünden eskiyse
      // kopmuş seri geri yüklenmez (bkz. resolveEffectiveStreak).
      final rawCloudLast = userData['lastWorkoutAt'];
      final cloudLastWorkoutDate = rawCloudLast is String
          ? DateTime.tryParse(rawCloudLast)
          : rawCloudLast is Timestamp
              ? rawCloudLast.toDate()
              : null;
      final effectiveStreak = resolveEffectiveStreak(
        localStreak: localStreak,
        cloudStreak: cloudStreak,
        localLastWorkoutDate: localLastWorkoutDate,
        cloudLastWorkoutDate: cloudLastWorkoutDate,
      );

      await userDocRef.set({
        'totalWorkouts': effectiveTotal,
        'streak': effectiveStreak,
        'lastActiveAt': FieldValue.serverTimestamp(),
        if (localLastWorkoutDate != null)
          'lastWorkoutAt': localLastWorkoutDate.toIso8601String(),
      }, SetOptions(merge: true));

      return {
        'totalWorkouts': effectiveTotal,
        'streak': effectiveStreak,
      };
    } catch (_) {
      return {
        'totalWorkouts': localTotalWorkouts ?? 0,
        'streak': localStreak ?? 0,
      };
    }
  }

  /// Kullanıcının mevcut istatistiklerini getir
  Future<Map<String, dynamic>?> getUserStats() async {
    try {
      final uid = await getOrCreateUserId();
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.data();
    } catch (_) {
      return null;
    }
  }

  /// workout_sessions koleksiyonundaki oturumları listele
  Future<List<Map<String, dynamic>>> getWorkoutSessions() async {
    try {
      final uid = await getOrCreateUserId();
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('workout_sessions')
          .orderBy('completedAt', descending: true)
          .get();
      return snapshot.docs.map((d) => d.data()).toList();
    } catch (_) {
      return [];
    }
  }

  // 2. Kullanıcı Profil ve Biyometrik Verilerini Güncelleme
  Future<void> syncUserProfile(Map<String, dynamic> profileData) async {
    final uid = await getOrCreateUserId();
    await _firestore.collection('users').doc(uid).set({
      ...profileData,
      'lastActiveAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // 3. Egzersiz Kütüphanesini Buluta Tohumlama (Seed Database)
  Future<void> seedExerciseLibrary(List<Map<String, dynamic>> exercises) async {
    final batch = _firestore.batch();
    final collection = _firestore.collection('exercises');

    for (final exercise in exercises) {
      final docRef = collection.doc(exercise['id'] as String);
      batch.set(docRef, exercise, SetOptions(merge: true));
    }

    await batch.commit();
  }

  // 4. Buluttan Egzersizleri Canlı Dinleme (Stream)
  Stream<List<Map<String, dynamic>>> streamExercises() {
    return _firestore.collection('exercises').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => doc.data()).toList();
    });
  }

  // 5. Egzersiz Kataloğunu Sürümlü Tohumlama
  /// `meta/exercise_catalog.version` yerel [kExerciseCatalogVersion]'dan
  /// küçükse (veya yoksa) tüm kütüphane `merge: true` ile yeniden yazılır.
  /// Dokümanlar `compartments`, `type`, `schemaVersion` ve eski `muscles`
  /// alanlarını içerir.
  Future<void> seedIfNeeded() async {
    try {
      final metaRef = _firestore
          .collection(kCatalogMetaCollection)
          .doc(kCatalogMetaDoc);
      final meta = await metaRef.get();
      if (!shouldUpsertExerciseCatalog(meta.data()?['version'])) {
        return;
      }

      final batch = _firestore.batch();
      final collection = _firestore.collection('exercises');
      buildExerciseCatalogDocs().forEach((id, doc) {
        batch.set(collection.doc(id), {
          ...doc,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
      batch.set(metaRef, {
        'version': kExerciseCatalogVersion,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (_) {
      // Sessiz hata yönetimi
    }
  }

  // 6. Kullanıcının Antrenman Geçmişini Canlı Dinleme (Tarihe Göre Azalan / Descending)
  Stream<List<WorkoutSessionSummary>> getWorkoutSessionsStream() async* {
    final uid = await getOrCreateUserId();
    yield* _firestore
        .collection('users')
        .doc(uid)
        .collection('workout_sessions')
        .orderBy('completedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return WorkoutSessionSummary.fromFirestore(doc.id, doc.data());
      }).toList();
    });
  }

  // 7. Özel Programlar (users/{uid}/custom_programs)
  CollectionReference<Map<String, dynamic>> _customProgramsRef(String uid) {
    return _firestore.collection('users').doc(uid).collection('custom_programs');
  }

  /// Buluttaki özel programları getirir. Hata durumunda istisna fırlatır;
  /// çağıran taraf yerel veriyle devam etmelidir.
  Future<List<CustomProgram>> fetchCustomPrograms() async {
    final uid = await getOrCreateUserId();
    final snapshot = await _customProgramsRef(uid).get();
    final programs = <CustomProgram>[];
    for (final doc in snapshot.docs) {
      try {
        programs.add(CustomProgram.fromJson(doc.data()));
      } catch (_) {
        // Bozuk kayıtları atla
      }
    }
    return programs;
  }

  Future<void> upsertCustomProgram(CustomProgram program) async {
    final uid = await getOrCreateUserId();
    await _customProgramsRef(uid).doc(program.id).set({
      ...program.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteCustomProgram(String programId) async {
    final uid = await getOrCreateUserId();
    await _customProgramsRef(uid).doc(programId).delete();
  }

  // 8. Kas Toparlanma Durumu (users/{uid}/muscle_recovery/{id})
  /// Seans sonrası kompartıman kayıtlarını (18 id) ve eski sürümler için
  /// bölge kayıtlarını (6 id) mevcut dokümanlarla birleştirerek yazar.
  /// Ayrıntı: [buildRecoveryWrites].
  Future<void> saveSessionRecovery(
    Map<MuscleCompartment, CompartmentRecoveryRecord> incoming,
  ) async {
    if (incoming.isEmpty) return;
    try {
      final uid = await getOrCreateUserId();
      final userRef = _firestore.collection('users').doc(uid);
      final recoveryRef = userRef.collection('muscle_recovery');

      final existing = <String, Map<String, dynamic>>{};
      for (final id in recoveryDocIdsFor(incoming)) {
        try {
          final data = (await recoveryRef.doc(id).get()).data();
          if (data != null) existing[id] = data;
        } catch (_) {
          // Okunamayan doküman: yeni kayıt olarak yazılır
        }
      }

      final batch = _firestore.batch();
      buildRecoveryWrites(incoming: incoming, existingDocs: existing)
          .forEach((id, data) {
        batch.set(recoveryRef.doc(id), {
          ...data,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
      batch.set(userRef, {
        'lastRecoveryUpdateAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (_) {
      // Sessiz hata yönetimi: UI akışını engellemez
    }
  }

  /// Kompartıman dokümanlarını önceleyen, eksikleri eski bölge
  /// dokümanlarından tamamlayan canlı toparlanma durumu.
  Stream<MuscleRecoveryState> getMuscleRecoveryStream() async* {
    final uid = await getOrCreateUserId();
    yield* _firestore
        .collection('users')
        .doc(uid)
        .collection('muscle_recovery')
        .snapshots()
        .map((snapshot) {
      return parseRecoveryDocs({
        for (final doc in snapshot.docs) doc.id: doc.data(),
      });
    });
  }
}
