import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

/// Karta podle DESIGN.md (Level 1: čisté pozadí + 1px hairline rámeček, radius 16px).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: borderColor ?? palette.border),
    );
    final childWithPadding = Padding(
      padding: padding,
      child: child,
    );

    return Material(
      color: backgroundColor ?? palette.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? childWithPadding
          : InkWell(
              onTap: onTap,
              child: childWithPadding,
            ),
    );
  }
}

/// Informační banner s levým akcentovým pruhem (upozornění, chyby, offline režim).
class AccentBanner extends StatelessWidget {
  const AccentBanner({
    super.key,
    required this.title,
    required this.message,
    required this.color,
    required this.backgroundColor,
    required this.icon,
    this.trailing,
  });

  final String title;
  final String message;
  final Color color;
  final Color backgroundColor;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.palette.textPrimary,
                      ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
