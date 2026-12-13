import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/feedback_ticket.dart';
import '../../state/app_providers.dart';
import '../../state/auth_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/statute_badge.dart';
import '../../widgets/status_badge.dart';

class TicketDetailScreen extends ConsumerStatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  ConsumerState<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final _scrollController = ScrollController();
  final _noteController = TextEditingController();
  final _replyController = TextEditingController();

  bool _noteInitialized = false;
  bool _savingNote = false;
  bool _sendingReply = false;
  bool _sendPush = false;
  bool _showScrollToBottom = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final shouldShow = (pos.maxScrollExtent - pos.pixels) > 64;
    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  static const _quickTemplates = [
    (
      label: 'Děkujeme za podnět',
      body:
          'Děkujeme za nahlášení! Váš podnět jsme převzali ke kontrole a budeme vás informovat o výsledku.',
    ),
    (
      label: 'Opraveno v aktualizaci',
      body:
          'Děkujeme za trpělivost. Chybu jsme opravili v nejnovější aktualizaci obsahu – stačí aplikaci otevřít s připojením k internetu.',
    ),
    (
      label: 'Prosba o upřesnění',
      body:
          'Prosíme o bližší popis situace (typ smlouvy DPP/DPČ/HPP nebo zadanou částku), abychom mohli chování přesně ověřit.',
    ),
  ];

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _noteController.dispose();
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _changeStatus(
    FeedbackTicket ticket,
    TicketStatus newStatus,
  ) async {
    if (ticket.status == newStatus) return;
    final adminName =
        ref.read(currentAdminProvider)?.effectiveName ?? 'Admin';
    await ref.read(ticketRepositoryProvider).updateStatus(
          ticketId: ticket.id,
          newStatus: newStatus,
          adminName: adminName,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stav změněn na „${newStatus.labelCs}“.')),
      );
    }
  }

  Future<void> _saveAdminNote(FeedbackTicket ticket) async {
    setState(() => _savingNote = true);
    try {
      await ref.read(ticketRepositoryProvider).updateAdminNote(
            ticketId: ticket.id,
            adminNote: _noteController.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Interní poznámka byla uložena.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  Future<void> _sendReply(FeedbackTicket ticket) async {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;

    final adminName =
        ref.read(currentAdminProvider)?.effectiveName ?? 'Admin';

    setState(() => _sendingReply = true);
    try {
      final result = await ref.read(ticketRepositoryProvider).sendAdminReply(
            ticketId: ticket.id,
            text: text,
            adminName: adminName,
            sendPush: _sendPush && ticket.hasFcmToken,
          );
      _replyController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      if (mounted) {
        final String snackText;
        if (result.pushSent) {
          snackText = 'Odpověď odeslána včetně push notifikace.';
        } else if (result.pushErrorMessage != null) {
          snackText =
              'Odpověď uložena do vlákna, ale push se neodeslal: ${result.pushErrorMessage}';
        } else {
          snackText = 'Odpověď byla přidána do vlákna.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(snackText)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nepodařilo se uložit odpověď. Zkuste to znovu.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingReply = false);
    }
  }

  String _formatDiagnosticKey(String key) {
    const labels = <String, String>{
      'appVersion': 'Verze aplikace',
      'buildMode': 'Režim buildu',
      'localLawExplanationsVersion': 'Verze vysvětlivek (cache)',
      'localTaxParametersVersion': 'Verze daňových sazeb (cache)',
      'lastSyncAt': 'Poslední synchronizace',
      'sourceScreen': 'Obrazovka odeslání',
      'contractsCount': 'Počet smluv v zařízení',
      'os': 'Operační systém',
      'platform': 'Platforma',
      'osVersion': 'Verze systému',
      'device': 'Zařízení',
      'deviceModel': 'Model zařízení',
      'screenSize': 'Rozlišení displeje',
      'textScaleFactor': 'Zvětšení písma',
      'themeMode': 'Režim vzhledu',
      'locale': 'Jazyk systému',
      'timezone': 'Časové pásmo',
      'isOnline': 'Připojení k internetu',
      'connectionType': 'Typ připojení',
      'notificationsEnabled': 'Push notifikace',
      'lastAppError': 'Poslední chyba v aplikaci',
    };
    return labels[key] ?? key;
  }

  String _formatDiagnosticValue(String key, dynamic value) {
    if (value == null) return '—';
    if (value is bool) {
      if (key == 'isOnline') return value ? 'Online' : 'Offline';
      if (key == 'notificationsEnabled') {
        return value ? 'Povoleny' : 'Zakázány';
      }
      return value ? 'Ano' : 'Ne';
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ticketAsync = ref.watch(ticketDetailProvider(widget.ticketId));
    final messagesAsync = ref.watch(ticketMessagesProvider(widget.ticketId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail hlášení'),
      ),
      body: ticketAsync.when(
        data: (ticket) {
          if (ticket == null) {
            return const Center(child: Text('Hlášení nebylo nalezeno.'));
          }
          if (!_noteInitialized) {
            _noteController.text = ticket.adminNote ?? '';
            _sendPush = ticket.hasFcmToken;
            _noteInitialized = true;
          }

          return Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    ListView(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 72),
                      children: [
                    // Základní informace o tiketu
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusPill.forTicket(context, ticket.status),
                              const SizedBox(width: 8),
                              StatuteBadge(text: ticket.category),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            ticket.title,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            ticket.description,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 14),
                          Divider(color: palette.border),
                          const SizedBox(height: 10),
                          _MetaRow(
                            icon: Icons.tag_rounded,
                            label: 'ID tiketu',
                            value: ticket.id,
                          ),
                          const SizedBox(height: 6),
                          _MetaRow(
                            icon: ticket.hasEmail
                                ? Icons.alternate_email_rounded
                                : Icons.person_off_outlined,
                            label: 'Kontakt',
                            value: ticket.hasEmail
                                ? ticket.userEmail!
                                : 'Anonymní uživatel (bez e-mailu)',
                          ),
                          const SizedBox(height: 6),
                          _MetaRow(
                            icon: Icons.schedule_rounded,
                            label: 'Vytvořeno',
                            value: AppFormatters.dateTime(ticket.createdAt),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Přepínání stavu
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Stav zpracování',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final status in TicketStatus.values)
                                ChoiceChip(
                                  label: Text(status.labelCs),
                                  selected: ticket.status == status,
                                  onSelected: (_) =>
                                      _changeStatus(ticket, status),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Diagnostická data (pokud jsou přiložena)
                    if (ticket.includeDiagnostics ||
                        (ticket.diagnosticsData != null &&
                            ticket.diagnosticsData!.isNotEmpty)) ...[
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: ExpansionTile(
                          shape: const Border(),
                          leading: Icon(
                            Icons.phonelink_setup_rounded,
                            color: palette.primary,
                          ),
                          title: Text(
                            'Diagnostika zařízení',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            'Informace přiložené z klientské aplikace',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Column(
                                children: [
                                  if (ticket.diagnosticsData == null ||
                                      ticket.diagnosticsData!.isEmpty)
                                    const Text(
                                      'Uživatel povolil diagnostiku, ale data jsou prázdná.',
                                    )
                                  else ...[
                                    for (final entry
                                        in ticket.diagnosticsData!.entries)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                _formatDiagnosticKey(entry.key),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              flex: 3,
                                              child: Text(
                                                _formatDiagnosticValue(
                                                  entry.key,
                                                  entry.value,
                                                ),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                textAlign: TextAlign.end,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          final text = ticket
                                              .diagnosticsData!.entries
                                              .map(
                                                (e) =>
                                                    '${_formatDiagnosticKey(e.key)}: ${_formatDiagnosticValue(e.key, e.value)}',
                                              )
                                              .join('\n');
                                          await Clipboard.setData(
                                            ClipboardData(text: text),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Diagnostika zkopírována do schránky.',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.copy_rounded,
                                          size: 16,
                                        ),
                                        label: const Text(
                                          'Zkopírovat diagnostiku',
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Interní poznámka pro admina
                    AppCard(
                      backgroundColor: palette.warningSoft.withValues(
                        alpha: 0.45,
                      ),
                      borderColor: palette.warning.withValues(alpha: 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 17,
                                color: palette.warning,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Interní poznámka (jen pro admina)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(color: palette.warning),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _noteController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText:
                                  'Poznámky k řešení – uživatel je nikdy neuvidí…',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: _savingNote
                                  ? null
                                  : () => _saveAdminNote(ticket),
                              icon: const Icon(Icons.save_outlined, size: 18),
                              label: Text(
                                _savingNote ? 'Ukládám…' : 'Uložit poznámku',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Chatovací vlákno
                    Text(
                      'Komunikační vlákno',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    messagesAsync.when(
                      data: (messages) {
                        if (messages.isEmpty) {
                          return AppCard(
                            child: Text(
                              'Zatím bez zpráv. Můžete napsat odpověď níže.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          );
                        }
                        return Column(
                          children: [
                            for (final msg in messages) ...[
                              _ChatBubble(message: msg),
                              const SizedBox(height: 8),
                            ],
                          ],
                        );
                      },
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Text('Chyba zpráv: $e'),
                    ),
                      ],
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: AnimatedScale(
                        scale: _showScrollToBottom ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: AnimatedOpacity(
                          opacity: _showScrollToBottom ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: FloatingActionButton.small(
                            heroTag: 'ticket_scroll_bottom_fab',
                            tooltip: 'Sjet na konec chatu',
                            backgroundColor: palette.primaryDeep,
                            foregroundColor: Colors.white,
                            onPressed: _scrollToBottom,
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Rychlé šablony a pole pro odpověď
              Container(
                decoration: BoxDecoration(
                  color: palette.card,
                  border: Border(top: BorderSide(color: palette.border)),
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final tpl in _quickTemplates) ...[
                              ActionChip(
                                avatar: const Icon(
                                  Icons.bolt_rounded,
                                  size: 16,
                                ),
                                label: Text(tpl.label),
                                onPressed: () {
                                  _replyController.text = tpl.body;
                                },
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Checkbox(
                            value: ticket.hasFcmToken ? _sendPush : false,
                            onChanged: ticket.hasFcmToken
                                ? (v) => setState(() => _sendPush = v ?? false)
                                : null,
                          ),
                          Expanded(
                            child: Text(
                              ticket.hasFcmToken
                                  ? 'Odeslat uživateli push notifikaci o odpovědi'
                                  : 'Push notifikace není dostupná (chybí FCM token zařízení)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _replyController,
                              minLines: 1,
                              maxLines: 4,
                              decoration: InputDecoration(
                                hintText:
                                    'Odpovědět jako ${ref.watch(currentAdminProvider)?.effectiveName ?? 'Admin'}…',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed:
                                _sendingReply ? null : () => _sendReply(ticket),
                            icon: _sendingReply
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Chyba načítání detailu: $e')),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Icon(icon, size: 15, color: palette.textMuted),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final TicketMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (message.sender == TicketMessageSender.system) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: palette.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            '${message.text} • ${AppFormatters.dateTime(message.timestamp)}',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final isAdmin = message.sender == TicketMessageSender.admin;
    return Align(
      alignment: isAdmin ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isAdmin ? palette.primaryDeep : palette.card,
            borderRadius: BorderRadius.circular(14),
            border: isAdmin ? null : Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message.senderName.isNotEmpty
                        ? message.senderName
                        : message.sender.labelCs,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isAdmin
                              ? const Color(0xFFB6C4FF)
                              : palette.primary,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppFormatters.dateTime(message.timestamp),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isAdmin
                              ? const Color(0xFFDCE1FF)
                              : palette.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                message.text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isAdmin ? Colors.white : palette.textPrimary,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
