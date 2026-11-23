import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// A grouped section: a small header label sitting just above a rounded card
/// (One UI style). The card has no border or shadow — it reads as a surface
/// purely through contrast with the page background.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.title,
    this.accent,
    this.margin,
    this.padding = const EdgeInsets.all(Spacing.lg),
    this.trailing,
  });

  final String? title;

  /// Colour of the header label (defaults to secondary text). Use it to mark
  /// sections that matter, e.g. emergency settings in red.
  final Color? accent;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry padding;

  /// Optional widget at the right end of the header line.
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasTitle = title != null && title!.isNotEmpty;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasTitle)
            SectionLabel(title!, color: accent, trailing: trailing),
          Container(
            padding: padding,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(Radii.lg),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// The small header label that sits above a card or a group of tiles.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.color, this.trailing});

  final String text;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.xs + 2, 0, Spacing.xs, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppText.label.copyWith(color: color ?? c.textSecondary),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
