import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

/// Pilulkový štítek právní citace (Space Grotesk) z DESIGN.md.
class StatuteBadge extends StatelessWidget {
  const StatuteBadge({
    super.key,
    required this.text,
    this.highlighted = false,
  });

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? palette.primarySoft : palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlighted
              ? palette.primary.withValues(alpha: 0.3)
              : palette.borderStrong,
        ),
      ),
      child: Text(
        text,
        style: AppTypography.statuteLabel(
          color: highlighted ? palette.primary : palette.textPrimary,
          fontSize: 11.5,
        ),
      ),
    );
  }
}
