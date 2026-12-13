import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../state/auth_providers.dart';
import '../../widgets/app_card.dart';

class BiometricGateScreen extends ConsumerStatefulWidget {
  const BiometricGateScreen({super.key});

  @override
  ConsumerState<BiometricGateScreen> createState() =>
      _BiometricGateScreenState();
}

class _BiometricGateScreenState extends ConsumerState<BiometricGateScreen>
    with WidgetsBindingObserver {
  bool _checking = false;
  String? _statusText;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_triggerUnlock);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_checking && _statusText == null) {
      _triggerUnlock();
    }
  }

  Future<void> _triggerUnlock() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _statusText = null;
    });

    final service = ref.read(biometricServiceProvider);
    final available = await service.isBiometricAvailable();
    if (!mounted) return;
    if (!available) {
      // Pokud uživatel mezitím vypnul zámek obrazovky v systému, odemkneme.
      ref.read(biometricLockedProvider.notifier).state = false;
      return;
    }

    final ok = await service.authenticate();
    if (!mounted) return;
    if (ok) {
      ref.read(biometricLockedProvider.notifier).state = false;
    } else {
      setState(() {
        _checking = false;
        _statusText =
            'Ověření nebylo dokončeno. Zkuste to znovu nebo se přihlaste heslem.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Administrace uzamčena',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pro přístup k administraci potvrďte svou identitu otiskem prstu, Face ID nebo heslem/PINem zařízení.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    if (_statusText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _statusText!,
                        style: TextStyle(color: palette.danger, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _checking ? null : _triggerUnlock,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: const Text('Odemknout (biometrika / PIN)'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () async {
                        final email = ref.read(currentAdminProvider)?.email;
                        if (email != null && email.isNotEmpty) {
                          await ref
                              .read(loginPreferencesServiceProvider)
                              .saveLastEmail(email);
                        }
                        ref.read(biometricLockedProvider.notifier).state = false;
                        ref.read(demoModeProvider.notifier).state = false;
                        ref.read(adminNicknameOverrideProvider.notifier).state =
                            null;
                        await ref.read(authServiceProvider)?.signOut();
                      },
                      icon: const Icon(Icons.password_rounded, size: 18),
                      label: const Text('Přihlásit se znovu heslem'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
