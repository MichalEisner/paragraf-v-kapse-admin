import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Ukládá poslední úspěšně použitou e-mailovou adresu administrátora
/// pro předvyplnění přihlašovacího formuláře.
class LoginPreferencesService {
  LoginPreferencesService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const _lastEmailKey = 'admin_last_login_email';

  final FlutterSecureStorage _storage;

  Future<String?> getLastEmail() async {
    try {
      final raw = await _storage.read(key: _lastEmailKey);
      if (raw == null || raw.trim().isEmpty) return null;
      return raw.trim();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    try {
      await _storage.write(key: _lastEmailKey, value: trimmed);
    } catch (_) {}
  }
}
