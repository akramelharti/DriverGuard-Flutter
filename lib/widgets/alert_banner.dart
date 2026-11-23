import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../i18n/i18n.dart';
import '../models/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pulse_opacity.dart';

/// Tinted card with a pulsing icon showing the current alert: DANGER pulses
/// fast, WARNING slowly, SAFE is steady.
class AlertBanner extends StatelessWidget {
  const AlertBanner({super.key, required this.level, this.message});

  final AlertLevel level;
  final String? message;

  static IconData iconFor(AlertLevel level) => switch (level) {
        AlertLevel.safe => Ionicons.checkmark,
        AlertLevel.warning => Ionicons.eyeOff,
        AlertLevel.danger => Ionicons.warning,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = c.alert(level);

    final peak = switch (level) {
      AlertLevel.danger => 0.35,
      AlertLevel.warning => 0.55,
      AlertLevel.safe => null,
    };
    final period = level == AlertLevel.danger
        ? const Duration(milliseconds: 400)
        : const Duration(milliseconds: 800);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, Spacing.lg, 12),
      decoration: BoxDecoration(
        color: c.alertSoft(level),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: [
          PulseOpacity(
            rest: 1,
            peak: peak,
            period: period,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(iconFor(level), size: 19, color: Colors.white),
            ),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.t('alert.${level.wire}.label'),
                  style: AppText.h3.copyWith(color: color, fontSize: 16),
                ),
                const SizedBox(height: 1),
                Text(
                  message ?? context.t('alert.${level.wire}.msg'),
                  style: AppText.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
