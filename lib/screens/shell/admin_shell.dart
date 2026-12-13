import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/default_law_explanations.dart';
import '../../models/admin_user.dart';
import '../../services/admin_push_service.dart';
import '../../state/app_providers.dart';
import '../../state/auth_providers.dart';
import '../../widgets/confirmation_dialog.dart';
import '../dashboard/dashboard_screen.dart';
import '../explanations/explanations_list_screen.dart';
import '../notifications/notifications_screen.dart';
import '../settings/settings_screen.dart';
import '../tax/tax_parameters_screen.dart';
import '../tickets/ticket_detail_screen.dart';
import '../tickets/tickets_list_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key, required this.admin});

  final AdminUser admin;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  AdminPushService? _pushService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_initAdminPushIfEnabled);
    if (widget.admin.email.isNotEmpty) {
      Future.microtask(() {
        if (!mounted || ref.read(demoModeProvider)) return;
        ref
            .read(loginPreferencesServiceProvider)
            .saveLastEmail(widget.admin.email);
      });
    }
  }

  Future<void> _initAdminPushIfEnabled() async {
    if (!mounted) return;
    final isDemo = ref.read(demoModeProvider);
    final pushService = ref.read(adminPushServiceProvider);
    if (isDemo || pushService == null) return;
    final enabled = await pushService.isPushEnabled();
    if (!enabled || !mounted) return;
    await _initAdminPush();
  }

  Future<String> _initAdminPush() async {
    if (!mounted) return 'Neaktivní';
    final isDemo = ref.read(demoModeProvider);
    final pushService = ref.read(adminPushServiceProvider);
    if (isDemo || pushService == null) return 'Ukázkový režim';
    _pushService = pushService;

    return pushService.initializeForAdmin(
      adminUid: widget.admin.uid,
      onOpenTicket: _openTicketById,
      onForegroundMessage: (title, body, ticketId) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(body.isNotEmpty ? '$title: $body' : title),
            action: ticketId != null
                ? SnackBarAction(
                    label: 'Otevřít',
                    textColor: Colors.white,
                    onPressed: () => _openTicketById(ticketId),
                  )
                : null,
          ),
        );
      },
    );
  }

  void _openTicketById(String ticketId) {
    if (!mounted) return;
    setState(() => _selectedIndex = 1);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TicketDetailScreen(ticketId: ticketId),
      ),
    );
  }

  @override
  void dispose() {
    _pushService?.disposeListeners();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      final bioEnabled = ref.read(biometricEnabledProvider).valueOrNull ?? false;
      if (bioEnabled) {
        ref.read(biometricLockedProvider.notifier).state = true;
      }
    } else if (state == AppLifecycleState.resumed) {
      // Pokud po uspání telefonu expiroval Auth token a některý stream spadl
      // do PERMISSION_DENIED, automaticky obnovíme token i streamy.
      final anyErrored = ref.read(explanationsStreamProvider).hasError ||
          ref.read(ticketsStreamProvider).hasError ||
          ref.read(notificationCampaignsProvider).hasError ||
          ref.read(syncManifestProvider).hasError;
      if (anyErrored) {
        refreshAdminDataStreams(ref);
      }
    }
  }

  static const _titles = [
    'Přehled',
    'Hlášení uživatelů',
    'Právní vysvětlivky',
    'Daňové sazby',
    'Hromadné notifikace',
  ];

  void _navigateToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activeAdmin = ref.watch(currentAdminProvider) ?? widget.admin;
    final openTickets = ref.watch(openTicketsCountProvider);
    final isDemo = ref.watch(demoModeProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final pages = [
      DashboardScreen(
        admin: activeAdmin,
        onNavigateTab: _navigateToTab,
      ),
      const TicketsListScreen(),
      const ExplanationsListScreen(),
      TaxParametersScreen(adminUid: activeAdmin.uid),
      NotificationsScreen(adminUid: activeAdmin.uid),
    ];

    Widget ticketBadgeIcon(IconData icon) {
      if (openTickets == 0) return Icon(icon);
      return Badge.count(count: openTickets, child: Icon(icon));
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titles[_selectedIndex],
                    style: Theme.of(context).textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isDemo
                        ? 'Paragraf v kapse – Ukázkový režim'
                        : 'Paragraf v kapse – Admin',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_selectedIndex == 2)
            PopupMenuButton<String>(
              tooltip: 'Akce vysvětlivek',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) async {
                if (value == 'seed_defaults') {
                  final confirmed = await showAppConfirmDialog(
                    context,
                    title: 'Nahrát výchozí vysvětlivky?',
                    message:
                        'Zapíšou se pouze chybějící položky ze ${kDefaultLawExplanations.length} výchozích vysvětlivek. Existující texty zůstanou zachovány.',
                    confirmLabel: 'Nahrát chybějící',
                  );
                  if (!confirmed || !context.mounted) return;
                  final added = await ref
                      .read(lawExplanationRepositoryProvider)
                      .seedDefaultExplanations(kDefaultLawExplanations);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          added > 0
                              ? 'Nahráno $added výchozích vysvětlivek a navýšena verze synchronizace.'
                              : 'Všechny výchozí vysvětlivky už v databázi existují.',
                        ),
                      ),
                    );
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem<String>(
                  value: 'seed_defaults',
                  child: Row(
                    children: [
                      Icon(Icons.download_for_offline_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Nahrát výchozí vysvětlivky'),
                    ],
                  ),
                ),
              ],
            ),
          IconButton(
            tooltip: 'Nastavení',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(
                    admin: activeAdmin,
                    onReinitializePush: _initAdminPush,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _navigateToTab,
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: palette.card,
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: Text('Přehled'),
                    ),
                    NavigationRailDestination(
                      icon: ticketBadgeIcon(Icons.support_agent_outlined),
                      selectedIcon:
                          ticketBadgeIcon(Icons.support_agent_rounded),
                      label: const Text('Hlášení'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book_rounded),
                      label: Text('Paragrafy'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.calculate_outlined),
                      selectedIcon: Icon(Icons.calculate_rounded),
                      label: Text('Sazby'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.campaign_outlined),
                      selectedIcon: Icon(Icons.campaign_rounded),
                      label: Text('Notifikace'),
                    ),
                  ],
                ),
                VerticalDivider(width: 1, color: palette.border),
                Expanded(
                  child: IndexedStack(
                    index: _selectedIndex,
                    children: pages,
                  ),
                ),
              ],
            )
          : IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
      bottomNavigationBar: isWide
          ? null
          : Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: NavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _navigateToTab,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded),
                    label: 'Přehled',
                  ),
                  NavigationDestination(
                    icon: ticketBadgeIcon(Icons.support_agent_outlined),
                    selectedIcon: ticketBadgeIcon(Icons.support_agent_rounded),
                    label: 'Hlášení',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'Paragrafy',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.calculate_outlined),
                    selectedIcon: Icon(Icons.calculate_rounded),
                    label: 'Sazby',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.campaign_outlined),
                    selectedIcon: Icon(Icons.campaign_rounded),
                    label: 'Notifikace',
                  ),
                ],
              ),
            ),
    );
  }
}
