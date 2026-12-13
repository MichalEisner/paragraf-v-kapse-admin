import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase_options.dart';
import '../models/admin_user.dart';
import '../services/admin_push_service.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/login_preferences_service.dart';

/// Indikuje, zda byla spuštěna konfigurace `flutterfire configure`.
final firebaseConfiguredProvider = Provider<bool>((ref) {
  return DefaultFirebaseOptions.isConfigured;
});

/// Umožňuje prohlédnout si aplikaci s ukázkovými daty ještě před založením Firebase projektu.
final demoModeProvider = StateProvider<bool>((ref) => false);

final authServiceProvider = Provider<AuthService?>((ref) {
  if (!ref.watch(firebaseConfiguredProvider)) return null;
  return FirebaseAdminAuthService();
});

final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService();
});

final loginPreferencesServiceProvider = Provider<LoginPreferencesService>((ref) {
  return LoginPreferencesService();
});

final adminPushServiceProvider = Provider<AdminPushService?>((ref) {
  if (!ref.watch(firebaseConfiguredProvider)) return null;
  return AdminPushService();
});

final adminPushEnabledProvider = FutureProvider<bool>((ref) async {
  final service = ref.watch(adminPushServiceProvider);
  if (service == null) return false;
  return service.isPushEnabled();
});

/// Stav uzamčení aplikace biometrikou (výchozí true pro nové spuštění aplikace;
/// projevuje se pouze tehdy, když má admin zámek zapnutý v [biometricEnabledProvider]).
final biometricLockedProvider = StateProvider<bool>((ref) => true);

final biometricEnabledProvider = FutureProvider<bool>((ref) async {
  return ref.watch(biometricServiceProvider).isLockEnabled();
});

/// Proud aktuálně přihlášeného a ověřeného administrátora.
final authStateProvider = StreamProvider<AdminUser?>((ref) {
  final isDemo = ref.watch(demoModeProvider);
  if (isDemo) {
    return Stream.value(
      const AdminUser(
        uid: 'demo-admin',
        email: 'admin@paragrafvkapse.cz',
        displayName: 'Ukázkový Admin',
        verifiedByClaim: true,
        verifiedByCollection: true,
      ),
    );
  }

  final authService = ref.watch(authServiceProvider);
  if (authService == null) {
    return Stream.value(null);
  }
  return authService.watchAuthState();
});

/// Lokální okamžitý přepis přezdívky po uložení (pro okamžitou reakci v UI i chatu).
final adminNicknameOverrideProvider = StateProvider<String?>((ref) => null);

/// Aktuální administrátor s aplikovanou zvolenou přezdívkou.
final currentAdminProvider = Provider<AdminUser?>((ref) {
  final admin = ref.watch(authStateProvider).valueOrNull;
  if (admin == null) return null;
  final override = ref.watch(adminNicknameOverrideProvider);
  if (override != null && override.trim().isNotEmpty) {
    return admin.copyWith(nickname: override.trim());
  }
  return admin;
});
