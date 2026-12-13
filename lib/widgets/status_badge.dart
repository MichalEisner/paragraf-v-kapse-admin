import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../models/feedback_ticket.dart';
import '../models/notification_campaign.dart';

/// Pilulkový stavový štítek s jemným barevným pozadím.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.foregroundColor,
    required this.backgroundColor,
    this.icon,
  });

  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final IconData? icon;

  factory StatusPill.forTicket(BuildContext context, TicketStatus status) {
    final p = context.palette;
    switch (status) {
      case TicketStatus.submitted:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.tertiary,
          backgroundColor: p.tertiarySoft,
          icon: Icons.fiber_new_rounded,
        );
      case TicketStatus.inProgress:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.warning,
          backgroundColor: p.warningSoft,
          icon: Icons.pending_actions_rounded,
        );
      case TicketStatus.resolved:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.secondary,
          backgroundColor: p.secondarySoft,
          icon: Icons.check_circle_outline_rounded,
        );
      case TicketStatus.closed:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.textSecondary,
          backgroundColor: p.surfaceSubtle,
          icon: Icons.lock_outline_rounded,
        );
    }
  }

  factory StatusPill.forPublication(BuildContext context, bool isPublished) {
    final p = context.palette;
    if (isPublished) {
      return StatusPill(
        label: 'Publikováno',
        foregroundColor: p.secondary,
        backgroundColor: p.secondarySoft,
        icon: Icons.public_rounded,
      );
    }
    return StatusPill(
      label: 'Koncept',
      foregroundColor: p.textSecondary,
      backgroundColor: p.surfaceSubtle,
      icon: Icons.edit_note_rounded,
    );
  }

  factory StatusPill.forCampaign(
    BuildContext context,
    NotificationCampaignStatus status,
  ) {
    final p = context.palette;
    switch (status) {
      case NotificationCampaignStatus.sent:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.secondary,
          backgroundColor: p.secondarySoft,
          icon: Icons.check_rounded,
        );
      case NotificationCampaignStatus.sending:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.primary,
          backgroundColor: p.primarySoft,
          icon: Icons.schedule_send_rounded,
        );
      case NotificationCampaignStatus.failed:
        return StatusPill(
          label: status.labelCs,
          foregroundColor: p.danger,
          backgroundColor: p.dangerSoft,
          icon: Icons.error_outline_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
