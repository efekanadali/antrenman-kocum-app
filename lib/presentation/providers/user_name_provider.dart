// lib/presentation/providers/user_name_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calisthenics_app/data/services/auth_service.dart';

/// Kullanıcının Profil'den girdiği adın `SharedPreferences` anahtarı.
const kUserDisplayNameKey = 'user_display_name';

/// Ad hiç girilmemişse kullanılan güvenli hitap.
const kFallbackUserName = 'Sporcu';

/// Profil'de girilebilecek en uzun ad.
const kMaxUserNameLength = 40;

/// Ad metnini temizler: baştaki/sondaki boşluklar atılır, iç boşluklar teke
/// indirilir. Boş ya da yalnızca boşluksa `null`.
String? normalizeUserName(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (cleaned.isEmpty) return null;
  return cleaned.length > kMaxUserNameLength
      ? cleaned.substring(0, kMaxUserNameLength).trim()
      : cleaned;
}

/// Hitap edilecek tam adı çözer. Öncelik: Profil'de kayıtlı ad → Google'a
/// bağlı hesabın adı → [kFallbackUserName].
String resolveDisplayName({String? stored, String? linkedName}) =>
    normalizeUserName(stored) ??
    normalizeUserName(linkedName) ??
    kFallbackUserName;

/// Tam addan ilk kelime ("Efekan Adalı" → "Efekan").
String firstNameOf(String fullName) {
  final cleaned = normalizeUserName(fullName);
  if (cleaned == null) return kFallbackUserName;
  return cleaned.split(' ').first;
}

/// Profil'de kullanıcının girdiği ad (girilmemişse `null`). Değer
/// `SharedPreferences`'tan mikro görevde yüklenir; [setName] kalıcı yazar.
class UserNameNotifier extends Notifier<String?> {
  bool _userChanged = false;

  @override
  String? build() {
    Future.microtask(_loadFromStorage);
    return null;
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = normalizeUserName(prefs.getString(kUserDisplayNameKey));
      if (_userChanged) return;
      if (saved != null) state = saved;
    } catch (_) {
      // Okuma hatası: Google adı / "Sporcu" kullanılır.
    }
  }

  /// Adı kaydeder; boş metin kaydı siler ve varsayılana döner.
  Future<void> setName(String? raw) async {
    _userChanged = true;
    final cleaned = normalizeUserName(raw);
    state = cleaned;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (cleaned == null) {
        await prefs.remove(kUserDisplayNameKey);
      } else {
        await prefs.setString(kUserDisplayNameKey, cleaned);
      }
    } catch (_) {
      // Yazma hatası: ad bu oturum için bellekte kalır.
    }
  }
}

final userNameProvider =
    NotifierProvider<UserNameNotifier, String?>(UserNameNotifier.new);

/// Google'a bağlı hesabın görünen adı; bağlı değilse ya da Firebase
/// kullanılamıyorsa `null`.
final linkedAccountNameProvider = Provider<String?>((ref) {
  try {
    final user = ref.watch(authUserProvider).valueOrNull;
    final linked =
        user?.providerData.any((p) => p.providerId == 'google.com') ?? false;
    return linked ? user?.displayName : null;
  } catch (_) {
    return null;
  }
});

/// Uygulama genelinde hitap için tam ad (asla boş değil, fallback "Sporcu").
final currentUserNameProvider = Provider<String>((ref) {
  return resolveDisplayName(
    stored: ref.watch(userNameProvider),
    linkedName: ref.watch(linkedAccountNameProvider),
  );
});

/// Selamlamalar için ilk ad ("Merhaba Efekan").
final currentUserFirstNameProvider = Provider<String>((ref) {
  return firstNameOf(ref.watch(currentUserNameProvider));
});
