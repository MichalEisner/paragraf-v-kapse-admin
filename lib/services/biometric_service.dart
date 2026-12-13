import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Služba pro volitelné biometrické uzamčení administrační aplikace na mobilu.
class BiometricService {
  BiometricService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? storage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _storage = storage ?? const FlutterSecureStorage();

  static const _prefKey = 'admin_biometric_lock_enabled';

  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _storage;

  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isLockEnabled() async {
    try {
      final raw = await _storage.read(key: _prefKey);
      return raw == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setLockEnabled(bool enabled) async {
    try {
      await _storage.write(key: _prefKey, value: enabled.toString());
    } catch (_) {}
  }

  Future<bool> authenticate() async {
    try {
      return await _localAuth.authenticate(
        localizedReason:
            'Ověřte svou identitu pro odemčení Paragraf v kapse – Admin',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
