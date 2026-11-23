import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

enum PillVariant {
  /// Solid accent — the one main action on a screen.
  primary,

  /// Neutral filled — secondary actions ("Cancel").
  secondary,

  /// Solid red — destructive confirmations.
  danger,

  /// Soft red tint with red text — destructive entry points (e.g. "Delete
  /// account") that still need a confirmation step.
  tonalDanger,

  /// Text only, accent coloured — links.
  ghost,
}

/// Fully rounded button used throughout the app.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = PillVariant.primary,
    this.loading = false,
    this.height = 54,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final PillVariant variant;
  final bool loading;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color bg, Color fg) = switch (variant) {
      PillVariant.primary => (c.accent, c.onAccent),
      PillVariant.secondary => (c.fill, c.textPrimary),
      PillVariant.danger => (c.danger, Colors.white),
      PillVariant.tonalDanger => (c.dangerSoft, c.danger),
      PillVariant.ghost => (Colors.transparent, c.accent),
    };
    final enabled = onPressed != null && !loading;

    final content = loading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: fg),
                const SizedBox(width: Spacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyMedium.copyWith(
                    color: fg,
                    fontSize: variant == PillVariant.ghost ? 14.5 : 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );

    return Pressable(
      onTap: enabled ? onPressed : null,
      pressedScale: 0.96,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: (onPressed == null || loading) ? 0.55 : 1,
        child: Container(
          height: variant == PillVariant.ghost ? 44 : height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.xl),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
          alignment: Alignment.center,
          child: content,
        ),
      ),
    );
  }
}

/// Round icon-only button (e.g. the trash button next to "Export report").
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.color,
    this.background,
    this.size = 54,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? background;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onPressed,
      pressedScale: 0.92,
      semanticLabel: tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background ?? c.fill,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size * 0.4, color: color ?? c.textPrimary),
      ),
    );
  }
}
