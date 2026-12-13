import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'screens/auth/biometric_gate_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/admin_shell.dart';
import 'state/auth_providers.dart';
import 'state/theme_provider.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (_) {}
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
    } catch (_) {
      // Pokud selže inicializace před dokončením konfigurace,
      // aplikace přejde na přihlašovací obrazovku s informací.
    }
  }

  runApp(
    const ProviderScope(
      child: ParagrafAdminApp(),
    ),
  );
}

class ParagrafAdminApp extends ConsumerWidget {
  const ParagrafAdminApp({super.key, this.useGoogleFonts = true});

  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Paragraf v kapse – Admin',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light(useGoogleFonts: useGoogleFonts),
      darkTheme: AppTheme.dark(useGoogleFonts: useGoogleFonts),
      locale: const Locale('cs', 'CZ'),
      supportedLocales: const [
        Locale('cs', 'CZ'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final isDemo = ref.watch(demoModeProvider);
    final bioLocked = ref.watch(biometricLockedProvider);
    final bioEnabledAsync = ref.watch(biometricEnabledProvider);

    return authState.when(
      data: (admin) {
        if (admin == null) {
          return const LoginScreen();
        }
        if (isDemo) {
          return AdminShell(admin: admin);
        }
        // Dokud načítáme preferenci zámku, neukazujeme obsah administrace.
        if (bioEnabledAsync.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final bioEnabled = bioEnabledAsync.valueOrNull ?? false;
        if (bioEnabled && bioLocked) {
          return const BiometricGateScreen();
        }
        return AdminShell(admin: admin);
      },
      loading: () => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      ),
      error: (_, _) => const LoginScreen(),
    );
  }
}
