import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/notification_campaign.dart';
import '../../state/app_providers.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/statute_badge.dart';
import '../../widgets/status_badge.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, required this.adminUid});

  final String adminUid;

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

  NotificationTopic _topic = NotificationTopic.lawUpdates;
  NotificationActionType _actionType = NotificationActionType.openExplanations;
  bool _previewIos = false;
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final extraWarning = _topic == NotificationTopic.allUsers
        ? '\n\nPOZOR: Tato zpráva bude doručena VŠEM uživatelům aplikace!'
        : '';

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Odeslat hromadnou notifikaci?',
      message:
          'Cílová skupina: ${_topic.labelCs}\nAkce: ${_actionType.labelCs}$extraWarning',
      confirmLabel: 'Odeslat notifikaci',
      isDestructive: _topic == NotificationTopic.allUsers,
    );
    if (!confirmed) return;

    setState(() => _sending = true);
    try {
      final result = await ref.read(notificationRepositoryProvider).sendCampaign(
            title: _titleCtrl.text,
            body: _bodyCtrl.text,
            topic: _topic,
            actionType: _actionType,
            sentByUid: widget.adminUid,
          );

      if (!mounted) return;
      if (result.status == NotificationCampaignStatus.failed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Odeslání selhalo: ${result.errorMessage ?? 'Neznámá chyba'}',
            ),
          ),
        );
      } else {
        _titleCtrl.clear();
        _bodyCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hromadná notifikace byla předána ke doručení.'),
          ),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        final msg = e.code == 'not-found'
            ? 'Cloud Function sendCampaignNotification zatím není nasazena ve Firebase.'
            : (e.message ?? e.code);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chyba odesílání notifikace: $msg')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nepodařilo se odeslat hromadnou notifikaci.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final campaignsAsync = ref.watch(notificationCampaignsProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Form(
          key: _formKey,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nová hromadná notifikace',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleCtrl,
                  onChanged: (_) => setState(() {}),
                  maxLength: 65,
                  decoration: const InputDecoration(
                    labelText: 'Nadpis notifikace *',
                    hintText: 'např. Nové limity pro DPP od ledna',
                  ),
                  validator: (v) =>
                      AppValidators.requiredText(v, label: 'Nadpis'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _bodyCtrl,
                  onChanged: (_) => setState(() {}),
                  maxLines: 3,
                  maxLength: 180,
                  decoration: const InputDecoration(
                    labelText: 'Text zprávy *',
                    hintText:
                        'Krátká a srozumitelná zpráva pro zamykací obrazovku…',
                  ),
                  validator: (v) =>
                      AppValidators.requiredText(v, label: 'Text zprávy'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<NotificationTopic>(
                  initialValue: _topic,
                  decoration: const InputDecoration(
                    labelText: 'Cílová skupina (FCM topic)',
                  ),
                  items: [
                    for (final topic in NotificationTopic.values)
                      DropdownMenuItem(
                        value: topic,
                        child: Text(topic.labelCs),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _topic = v);
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  _topic.descriptionCs,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<NotificationActionType>(
                  initialValue: _actionType,
                  decoration: const InputDecoration(
                    labelText: 'Cílová obrazovka po otevření',
                  ),
                  items: [
                    for (final action in NotificationActionType.values)
                      DropdownMenuItem(
                        value: action,
                        child: Text(action.labelCs),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _actionType = v);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Live náhled zamykací obrazovky
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    'Live náhled na zamykací obrazovce',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Android')),
                      ButtonSegment(value: true, label: Text('iOS')),
                    ],
                    selected: {_previewIos},
                    onSelectionChanged: (s) =>
                        setState(() => _previewIos = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _previewIos
                        ? Colors.white.withValues(alpha: 0.92)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(_previewIos ? 18 : 14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Image.asset(
                          'assets/images/client_app_logo.png',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Paragraf v kapse',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: _previewIos
                                        ? const Color(0xFF475569)
                                        : const Color(0xFF94A3B8),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'nyní',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _previewIos
                                        ? const Color(0xFF64748B)
                                        : const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _titleCtrl.text.trim().isEmpty
                                  ? 'Nadpis vaší notifikace'
                                  : _titleCtrl.text.trim(),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _previewIos
                                    ? const Color(0xFF0F172A)
                                    : Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _bodyCtrl.text.trim().isEmpty
                                  ? 'Text zprávy se zobrazí zde přesně tak, jak jej uvidí uživatel na telefonu.'
                                  : _bodyCtrl.text.trim(),
                              style: TextStyle(
                                fontSize: 13,
                                color: _previewIos
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sending ? null : _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(
                    _sending ? 'Odesílám…' : 'Odeslat přes Cloud Function',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'Historie odeslaných kampaní',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        campaignsAsync.when(
          data: (campaigns) {
            if (campaigns.isEmpty) {
              return AppCard(
                child: Text(
                  'Zatím nebyla odeslána žádná kampaň.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              );
            }
            return Column(
              children: [
                for (final c in campaigns) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill.forCampaign(context, c.status),
                            const SizedBox(width: 8),
                            StatuteBadge(text: c.topic.labelCs),
                            const Spacer(),
                            Text(
                              AppFormatters.dateTime(c.sentAt),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          c.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.body,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (c.errorMessage != null &&
                            c.errorMessage!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Chyba: ${c.errorMessage}',
                            style: TextStyle(
                              color: palette.danger,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Chyba načítání historie kampaní: $e'),
        ),
      ],
    );
  }
}
