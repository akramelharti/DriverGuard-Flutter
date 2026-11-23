import 'package:flutter/material.dart';

import '../i18n/i18n.dart';
import '../models/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

enum BadgeSize { sm, md, lg }

/// Soft tinted pill with a status dot showing the alert level. Sizes itself to
/// its content; the parent decides alignment.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.level,
    this.label,
    this.size = BadgeSize.md,
    this.background,
  });

  final AlertLevel level;
  final String? label;
  final BadgeSize size;

  /// Overrides the tinted background (e.g. a glass colour over the camera).
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = c.alert(level);

    final (double padV, double padH, double font, double dot) = switch (size) {
      BadgeSize.sm => (4.0, 10.0, 12.0, 6.0),
      BadgeSize.md => (6.0, 12.0, 13.0, 7.0),
      BadgeSize.lg => (9.0, 16.0, 15.0, 8.0),
    };

    return Container(
      padding: EdgeInsets.symmetric(vertical: padV, horizontal: padH),
      decoration: BoxDecoration(
        color: background ?? c.alertSoft(level),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: dot),
          Flexible(
            child: Text(
              label ?? context.t('alert.${level.wire}.label'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(color: color, fontSize: font),
            ),
          ),
        ],
      ),
    );
  }
}
