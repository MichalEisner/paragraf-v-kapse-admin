import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../services/auth_service.dart';
import '../../state/auth_providers.dart';
import '../../widgets/app_card.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoadingEmail = false;
  bool _isLoadingGoogle = false;
  String? _errorMessage;

  bool get _isBusy => _isLoadingEmail || _isLoadingGoogle;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadLastEmail);
  }

  Future<void> _loadLastEmail() async {
    final savedEmail =
        await ref.read(loginPreferencesServiceProvider).getLastEmail();
    if (!mounted || savedEmail == null) return;
    if (_emailController.text.trim().isEmpty) {
      setState(() {
        _emailController.text = savedEmail;
        _emailController.selection = TextSelection.collapsed(
          offset: savedEmail.length,
        );
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signInWithEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = ref.read(authServiceProvider);
    if (auth == null) return;

    setState(() {
      _isLoadingEmail = true;
      _errorMessage = null;
    });

    try {
      final admin = await auth.signInWithEmailAndPassword(
        email: _emailController.text,
        password: _passwordController.text,
      );
      await ref.read(loginPreferencesServiceProvider).saveLastEmail(
            admin.email.isNotEmpty ? admin.email : _emailController.text,
          );
      ref.read(biometricLockedProvider.notifier).state = false;
    } on AdminAuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Neočekávaná chyba přihlášení: $e');
    } finally {
      if (mounted) setState(() => _isLoadingEmail = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    final auth = ref.read(authServiceProvider);
    if (auth == null) return;

    setState(() {
      _isLoadingGoogle = true;
      _errorMessage = null;
    });

    try {
      final admin = await auth.signInWithGoogle();
      if (admin.email.isNotEmpty) {
        await ref
            .read(loginPreferencesServiceProvider)
            .saveLastEmail(admin.email);
      }
      ref.read(biometricLockedProvider.notifier).state = false;
    } on AdminAuthException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Chyba Google přihlášení: $e');
    } finally {
      if (mounted) setState(() => _isLoadingGoogle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final firebaseReady = ref.watch(firebaseConfiguredProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/images/app_logo.png',
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Paragraf v kapse',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'ADMINISTRACE',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: palette.primary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (!firebaseReady) ...[
                    AccentBanner(
                      title: 'Firebase projekt zatím není připojen',
                      message:
                          'Spusťte `flutterfire configure` po vytvoření Firebase projektu. Do té doby si můžete aplikaci prohlédnout v ukázkovém režimu.',
                      color: palette.warning,
                      backgroundColor: palette.warningSoft,
                      icon: Icons.cloud_off_rounded,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_errorMessage != null) ...[
                    AccentBanner(
                      title: 'Přihlášení zamítnuto',
                      message: _errorMessage!,
                      color: palette.danger,
                      backgroundColor: palette.dangerSoft,
                      icon: Icons.gpp_bad_outlined,
                    ),
                    const SizedBox(height: 16),
                  ],
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Přihlášení administrátora',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Přístup je povolen pouze ověřeným správcům obsahu.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _emailController,
                            enabled: firebaseReady && !_isBusy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Admin e-mail',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                            validator: AppValidators.email,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            enabled: firebaseReady && !_isBusy,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Heslo',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: AppValidators.password,
                            onFieldSubmitted: (_) => _signInWithEmail(),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: firebaseReady && !_isBusy
                                ? _signInWithEmail
                                : null,
                            child: _isLoadingEmail
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Přihlásit se e-mailem'),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(child: Divider(color: palette.border)),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'nebo',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Expanded(child: Divider(color: palette.border)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: firebaseReady && !_isBusy
                                ? _signInWithGoogle
                                : null,
                            icon: _isLoadingGoogle
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.account_circle_outlined),
                            label: const Text('Přihlásit se přes Google'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!firebaseReady) ...[
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: () {
                        ref.read(demoModeProvider.notifier).state = true;
                      },
                      icon: const Icon(Icons.preview_rounded),
                      label: const Text('Otevřít ukázkový režim (offline)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
