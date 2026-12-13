import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_user.dart';
import '../../models/feedback_ticket.dart';
import '../../state/app_providers.dart';
import '../../state/auth_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/metric_hero_card.dart';
import '../../widgets/statute_badge.dart';
import '../../widgets/status_badge.dart';
import '../explanations/explanation_editor_screen.dart';
import '../tickets/ticket_detail_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.admin,
    required this.onNavigateTab,
  });

  final AdminUser admin;
  final void Function(int tabIndex) onNavigateTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final manifestAsync = ref.watch(syncManifestProvider);
    final ticketsAsync = ref.watch(ticketsStreamProvider);
    final explanationsAsync = ref.watch(explanationsStreamProvider);
    final isDemo = ref.watch(demoModeProvider);

    final tickets = ticketsAsync.valueOrNull ?? const <FeedbackTicket>[];
    final submittedCount =
        tickets.where((t) => t.status == TicketStatus.submitted).length;
    final inProgressCount =
        tickets.where((t) => t.status == TicketStatus.inProgress).length;
    final openTickets = tickets.where((t) => t.status.isOpen).toList();
    final newestOpen = openTickets.isNotEmpty ? openTickets.first : null;

    final explanations = explanationsAsync.valueOrNull ?? const [];
    final publishedExplanations =
        explanations.where((e) => e.isPublished).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isDemo) ...[
          AccentBanner(
            title: 'Ukázkový režim bez připojení k Firebase',
            message:
                'Vidíte lokální ukázková data. Pro práci s reálnou databází připojte Firebase přes `flutterfire configure`.',
            color: palette.warning,
            backgroundColor: palette.warningSoft,
            icon: Icons.science_outlined,
          ),
          const SizedBox(height: 14),
        ],
        MetricHeroCard(
          eyebrow: 'Neřešená uživatelská hlášení',
          value: '${submittedCount + inProgressCount}',
          badgeText: '$submittedCount nových • $inProgressCount v řešení',
          subtitle:
              'Přihlášen: ${admin.effectiveName} (${admin.verifiedByClaim ? 'Custom Claim' : 'Kolekce admins'})',
          trailing: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: palette.primaryDeep,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: () {
              if (newestOpen != null) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TicketDetailScreen(ticketId: newestOpen.id),
                  ),
                );
              } else {
                onNavigateTab(1);
              }
            },
            child: Text(newestOpen != null ? 'Otevřít nejnovější' : 'Zobrazit'),
          ),
        ),
        const SizedBox(height: 16),

        // Stav offline synchronizačního manifestu
        manifestAsync.when(
          data: (manifest) => AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: palette.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Synchronizační manifest (offline cache)',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const StatuteBadge(text: 'app_config/sync_manifest'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ManifestStatTile(
                        label: 'Verze vysvětlivek',
                        value: 'v${manifest.lawExplanationsVersion}',
                        detail: '$publishedExplanations publikovaných',
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ManifestStatTile(
                        label: 'Verze daňových sazeb',
                        value: 'v${manifest.taxParametersVersion}',
                        detail: 'Kalkulačka mezd',
                        color: palette.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Poslední změna manifestu: ${AppFormatters.dateTime(manifest.lastUpdatedAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          loading: () => const AppCard(
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => AccentBanner(
            title: 'Nepodařilo se načíst sync_manifest',
            message: '$e',
            color: palette.danger,
            backgroundColor: palette.dangerSoft,
            icon: Icons.error_outline_rounded,
          ),
        ),

        const SizedBox(height: 18),
        Text(
          'Rychlé akce',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 460;
            final actions = [
              _QuickActionTile(
                icon: Icons.mark_chat_unread_outlined,
                color: palette.tertiary,
                softColor: palette.tertiarySoft,
                title: 'Nejnovější hlášení',
                subtitle: newestOpen != null
                    ? AppFormatters.truncate(newestOpen.title, 42)
                    : 'Všechna hlášení jsou vyřízena',
                onTap: () {
                  if (newestOpen != null) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TicketDetailScreen(ticketId: newestOpen.id),
                      ),
                    );
                  } else {
                    onNavigateTab(1);
                  }
                },
              ),
              _QuickActionTile(
                icon: Icons.add_circle_outline_rounded,
                color: palette.primary,
                softColor: palette.primarySoft,
                title: 'Přidat paragraf',
                subtitle: 'Nová právní vysvětlivka + video',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ExplanationEditorScreen(),
                    ),
                  );
                },
              ),
              _QuickActionTile(
                icon: Icons.tune_rounded,
                color: palette.secondary,
                softColor: palette.secondarySoft,
                title: 'Upravit sazby',
                subtitle: 'Limity DPP/DPČ, odvody a slevy',
                onTap: () => onNavigateTab(3),
              ),
              _QuickActionTile(
                icon: Icons.notifications_active_outlined,
                color: palette.warning,
                softColor: palette.warningSoft,
                title: 'Odeslat notifikaci',
                subtitle: 'Hromadný push přes FCM téma',
                onTap: () => onNavigateTab(4),
              ),
            ];

            if (!twoColumns) {
              return Column(
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    actions[i],
                    if (i < actions.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: actions[0]),
                    const SizedBox(width: 10),
                    Expanded(child: actions[1]),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: actions[2]),
                    const SizedBox(width: 10),
                    Expanded(child: actions[3]),
                  ],
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Aktivní hlášení',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            TextButton(
              onPressed: () => onNavigateTab(1),
              child: const Text('Zobrazit vše'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (openTickets.isEmpty)
          AppCard(
            child: Row(
              children: [
                Icon(Icons.verified_outlined, color: palette.secondary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Momentálně neevidujete žádná otevřená hlášení.'),
                ),
              ],
            ),
          )
        else
          for (final ticket in openTickets.take(3)) ...[
            AppCard(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TicketDetailScreen(ticketId: ticket.id),
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusPill.forTicket(context, ticket.status),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ticket.category,
                          style: Theme.of(context).textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        AppFormatters.dateTime(ticket.updatedAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ticket.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppFormatters.truncate(ticket.description, 100),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _ManifestStatTile extends StatelessWidget {
  const _ManifestStatTile({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  final String label;
  final String value;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.tabularNumber(
              Theme.of(context).textTheme.headlineMedium!.copyWith(
                    color: color,
                  ),
            ),
          ),
          const SizedBox(height: 2),
          Text(detail, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.color,
    required this.softColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color softColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: softColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
    );
  }
}
