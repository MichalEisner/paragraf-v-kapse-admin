import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/admin_user.dart';
import '../../state/auth_providers.dart';
import '../../state/theme_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/statute_badge.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.admin,
    required this.onReinitializePush,
  });

  final AdminUser admin;
  final Future<String> Function() onReinitializePush;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _testingPush = false;
  bool _togglingPush = false;
  String? _pushStatusDetail;

  Future<void> _showNicknameDialog(AdminUser activeAdmin) async {
    final newNickname = await showDialog<String>(
      context: context,
      builder: (_) => _NicknameDialog(
        initialNickname: activeAdmin.effectiveName,
      ),
    );

    if (newNickname == null || newNickname.isEmpty || !mounted) return;

    try {
      final isDemo = ref.read(demoModeProvider);
      if (!isDemo) {
        await ref.read(authServiceProvider)?.updateNickname(newNickname);
      }
      ref.read(adminNicknameOverrideProvider.notifier).state = newNickname;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Přezdívka změněna na „$newNickname“. Bude se zobrazovat u nových zpráv v chatu.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nepodařilo se uložit přezdívku: $e')),
        );
      }
    }
  }

  Future<void> _togglePush(AdminUser activeAdmin, bool enable) async {
    final isDemo = ref.read(demoModeProvider);
    final pushService = ref.read(adminPushServiceProvider);
    if (isDemo || pushService == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Push oznámení jsou dostupná po připojení k Firebase.'),
        ),
      );
      return;
    }

    setState(() => _togglingPush = true);
    try {
      await pushService.setPushEnabled(enable);
      if (enable) {
        final status = await widget.onReinitializePush();
        _pushStatusDetail = status;
      } else {
        await pushService.unregisterForAdmin(activeAdmin.uid);
        _pushStatusDetail = 'Oznámení vypnuta na tomto zařízení';
      }
      ref.invalidate(adminPushEnabledProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              enable
                  ? 'Push oznámení zapnuta ($_pushStatusDetail).'
                  : 'Push oznámení byla na tomto zařízení vypnuta.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _togglingPush = false);
    }
  }

  Future<void> _sendTestPush() async {
    final isDemo = ref.read(demoModeProvider);
    final pushService = ref.read(adminPushServiceProvider);
    if (isDemo || pushService == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Testovací oznámení vyžaduje připojený Firebase projekt.'),
        ),
      );
      return;
    }

    setState(() => _testingPush = true);
    try {
      final regStatus = await widget.onReinitializePush();
      final testResult = await pushService.sendSelfTestNotification();
      if (!mounted) return;
      setState(() => _pushStatusDetail = '$regStatus • $testResult');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text('$regStatus\n$testResult'),
        ),
      );
    } finally {
      if (mounted) setState(() => _testingPush = false);
    }
  }

  Future<void> _toggleBiometric(bool currentEnabled) async {
    final service = ref.read(biometricServiceProvider);
    if (!currentEnabled) {
      final available = await service.isBiometricAvailable();
      if (!available && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Na tomto zařízení není nastavena biometrika ani zámek obrazovky.',
            ),
          ),
        );
        return;
      }
    }

    await service.setLockEnabled(!currentEnabled);
    ref.invalidate(biometricEnabledProvider);
    if (!currentEnabled) {
      ref.read(biometricLockedProvider.notifier).state = false;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !currentEnabled
                ? 'Biometrický zámek zapnut – bude vyžadován při každém otevření aplikace.'
                : 'Biometrický zámek byl vypnut.',
          ),
        ),
      );
    }
  }

  Future<void> _signOut(AdminUser activeAdmin) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Odhlásit se?',
      message:
          'Opravdu se chcete odhlásit z administrace? Na tomto zařízení přestanou chodit push oznámení.',
      confirmLabel: 'Odhlásit se',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    final isDemo = ref.read(demoModeProvider);
    if (!isDemo) {
      if (activeAdmin.email.isNotEmpty) {
        await ref
            .read(loginPreferencesServiceProvider)
            .saveLastEmail(activeAdmin.email);
      }
      await ref
          .read(adminPushServiceProvider)
          ?.unregisterForAdmin(activeAdmin.uid);
    }
    ref.read(adminNicknameOverrideProvider.notifier).state = null;
    ref.read(demoModeProvider.notifier).state = false;
    ref.read(biometricLockedProvider.notifier).state = true;
    await ref.read(authServiceProvider)?.signOut();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeAdmin = ref.watch(currentAdminProvider) ?? widget.admin;
    final themeMode = ref.watch(themeModeProvider);
    final bioEnabled = ref.watch(biometricEnabledProvider).valueOrNull ?? false;
    final pushEnabled = ref.watch(adminPushEnabledProvider).valueOrNull ?? true;
    final isDemo = ref.watch(demoModeProvider);
    final pushService = ref.watch(adminPushServiceProvider);
    final statusText = _pushStatusDetail ?? pushService?.lastStatus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nastavení'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Účet administrátora a přezdívka
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Účet administrátora',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: palette.primarySoft,
                      child: Text(
                        activeAdmin.effectiveName.characters.first
                            .toUpperCase(),
                        style: TextStyle(
                          color: palette.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeAdmin.effectiveName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            activeAdmin.email,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatuteBadge(
                      text: activeAdmin.verifiedByClaim
                          ? 'Custom Claim'
                          : 'Kolekce admins',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: palette.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Přezdívka v chatu'),
                  subtitle: Text(activeAdmin.effectiveName),
                  trailing: const Icon(Icons.edit_outlined, size: 20),
                  onTap: () => _showNicknameDialog(activeAdmin),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Vzhled (Světlý / Tmavý / Systém)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vzhled aplikace',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Zvolte barevný motiv administrace.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                        label: Text('Systém'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                        label: Text('Světlý'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                        label: Text('Tmavý'),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (sel) {
                      ref.read(themeModeProvider.notifier).state = sel.first;
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Push oznámení
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Oznámení',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Push oznámení o tiketech'),
                  subtitle: Text(
                    isDemo
                        ? 'Dostupné po připojení k Firebase projektu.'
                        : 'Upozorní na nové hlášení i novou zprávu uživatele.',
                  ),
                  value: isDemo ? false : pushEnabled,
                  onChanged: (isDemo || _togglingPush)
                      ? null
                      : (v) => _togglePush(activeAdmin, v),
                ),
                if (statusText != null && !isDemo) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Stav: $statusText',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: (isDemo || !pushEnabled || _testingPush)
                        ? null
                        : _sendTestPush,
                    icon: _testingPush
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined, size: 18),
                    label: Text(
                      _testingPush
                          ? 'Odesílám test…'
                          : 'Odeslat testovací oznámení',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Zabezpečení (biometrika / PIN)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Zabezpečení',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Biometrický zámek'),
                  subtitle: const Text(
                    'Vyžadovat otisk prstu, Face ID nebo PIN při každém otevření aplikace.',
                  ),
                  value: bioEnabled,
                  onChanged: (_) => _toggleBiometric(bioEnabled),
                ),
                if (bioEnabled) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        ref.read(biometricLockedProvider.notifier).state = true;
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.lock_outline_rounded, size: 18),
                      label: const Text('Uzamknout aplikaci nyní'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 5. Odhlášení
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.danger,
              side: BorderSide(color: palette.danger.withValues(alpha: 0.45)),
            ),
            onPressed: () => _signOut(activeAdmin),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Odhlásit se'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog({required this.initialNickname});

  final String initialNickname;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNickname);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Změnit přezdívku'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tato přezdívka se bude zobrazovat uživatelům jako vaše jméno v chatu u hlášení.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'Přezdívka v chatu',
                hintText: 'např. Michal – Podpora',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Zadejte prosím přezdívku.';
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zrušit'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Uložit'),
        ),
      ],
    );
  }
}
