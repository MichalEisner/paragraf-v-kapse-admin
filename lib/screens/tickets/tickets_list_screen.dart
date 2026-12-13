import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/feedback_ticket.dart';
import '../../state/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/status_badge.dart';
import 'ticket_detail_screen.dart';

class TicketsListScreen extends ConsumerStatefulWidget {
  const TicketsListScreen({super.key});

  @override
  ConsumerState<TicketsListScreen> createState() => _TicketsListScreenState();
}

class _TicketsListScreenState extends ConsumerState<TicketsListScreen> {
  final _searchController = TextEditingController();
  TicketStatus? _selectedStatus;
  String? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ticketsAsync = ref.watch(ticketsStreamProvider);

    return Column(
      children: [
        Container(
          color: palette.card,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Hledat podle názvu, popisu, ID nebo e-mailu…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('Vše'),
                      selected: _selectedStatus == null,
                      onSelected: (_) => setState(() => _selectedStatus = null),
                    ),
                    const SizedBox(width: 8),
                    for (final status in TicketStatus.values) ...[
                      FilterChip(
                        label: Text(status.labelCs),
                        selected: _selectedStatus == status,
                        onSelected: (_) => setState(
                          () => _selectedStatus =
                              _selectedStatus == status ? null : status,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Kategorie',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Všechny kategorie'),
                  ),
                  for (final cat in FeedbackTicket.defaultCategories)
                    DropdownMenuItem<String?>(
                      value: cat,
                      child: Text(cat),
                    ),
                ],
                onChanged: (val) => setState(() => _selectedCategory = val),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: palette.border),
        Expanded(
          child: ticketsAsync.when(
            data: (allTickets) {
              final query = _searchController.text.trim().toLowerCase();
              final filtered = allTickets.where((ticket) {
                if (_selectedStatus != null && ticket.status != _selectedStatus) {
                  return false;
                }
                if (_selectedCategory != null &&
                    ticket.category != _selectedCategory) {
                  return false;
                }
                if (query.isNotEmpty) {
                  final matchesTitle =
                      ticket.title.toLowerCase().contains(query);
                  final matchesDesc =
                      ticket.description.toLowerCase().contains(query);
                  final matchesId = ticket.id.toLowerCase().contains(query);
                  final matchesEmail =
                      (ticket.userEmail ?? '').toLowerCase().contains(query);
                  if (!matchesTitle &&
                      !matchesDesc &&
                      !matchesId &&
                      !matchesEmail) {
                    return false;
                  }
                }
                return true;
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          size: 46,
                          color: palette.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Žádná hlášení neodpovídají zvoleným filtrům.',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final ticket = filtered[index];
                  return AppCard(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              TicketDetailScreen(ticketId: ticket.id),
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
                            if (ticket.includeDiagnostics)
                              Tooltip(
                                message: 'Obsahuje diagnostiku zařízení',
                                child: Icon(
                                  Icons.phonelink_setup_rounded,
                                  size: 16,
                                  color: palette.primary,
                                ),
                              ),
                            if (ticket.hasFcmToken) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'Možno odeslat push odpověď',
                                child: Icon(
                                  Icons.notifications_active_outlined,
                                  size: 16,
                                  color: palette.secondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ticket.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppFormatters.truncate(ticket.description, 120),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              ticket.hasEmail
                                  ? Icons.alternate_email_rounded
                                  : Icons.person_off_outlined,
                              size: 14,
                              color: palette.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                ticket.hasEmail
                                    ? ticket.userEmail!
                                    : 'Anonymní uživatel',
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
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: AppCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_reset_rounded,
                        size: 36,
                        color: palette.danger,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Nepodařilo se načíst hlášení',
                        style: Theme.of(context).textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$e',
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => refreshAdminDataStreams(ref),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Obnovit oprávnění a zkusit znovu'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
