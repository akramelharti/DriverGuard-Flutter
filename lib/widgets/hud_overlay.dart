import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../i18n/i18n.dart';
import '../models/enums.dart';
import '../models/fatigue_metrics.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/ear_calculator.dart';
import '../utils/format_time.dart';
import 'alert_banner.dart';
import 'gauge_bar.dart';
import 'glass.dart';
import 'pressable.dart';
import 'pulse_opacity.dart';
import 'status_badge.dart';

/// Approx. height of the Monitor screen's bottom control bar, plus a small gap.
const double kControlBarHeight = 100;

/// Heads-up display drawn over the camera preview, all on frosted glass:
/// session timer + status, a "no face" / error card, and a bottom panel with
/// live EAR / PERCLOS / blink readouts that expands into gauges + a banner.
class HUDOverlay extends StatefulWidget {
  const HUDOverlay({
    super.key,
    required this.metrics,
    required this.elapsedMs,
    required this.sensitivity,
    required this.faceLost,
    this.detectError,
  });

  final FatigueMetrics metrics;
  final int elapsedMs;
  final Sensitivity sensitivity;
  final bool faceLost;
  final String? detectError;

  @override
  State<HUDOverlay> createState() => _HUDOverlayState();
}

class _HUDOverlayState extends State<HUDOverlay> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final metrics = widget.metrics;
    final profile = kSensitivityProfiles[widget.sensitivity]!;
    final insets = MediaQuery.paddingOf(context);

    // Readouts stay neutral while healthy and only take a colour when
    // something is off, so a glance tells you whether to care.
    final earColor =
        metrics.ear < profile.earThreshold ? c.danger : c.textPrimary;
    final perclosColor = metrics.perclos > profile.perclosThreshold
        ? c.danger
        : (metrics.perclos > profile.perclosThreshold * 0.6
            ? c.warning
            : c.textPrimary);
    final blinkColor = (metrics.blinkRate > 35 || metrics.blinkRate < 8)
        ? c.warning
        : c.textPrimary;

    final error = widget.detectError;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.lg,
        insets.top + Spacing.md,
        Spacing.lg,
        insets.bottom + kControlBarHeight,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top row: timer + status.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Glass(
                radius: Radii.pill,
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PulseOpacity(
                      rest: 1,
                      peak: 0.25,
                      period: const Duration(milliseconds: 900),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: c.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Text(
                      formatDuration(widget.elapsedMs),
                      style: AppText.label.copyWith(
                        color: c.textPrimary,
                        fontSize: 14,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Glass(
                radius: Radii.pill,
                padding: const EdgeInsets.all(3),
                child: StatusBadge(level: metrics.alertLevel),
              ),
            ],
          ),

          if (error != null && error.isNotEmpty)
            _InfoCard(
              icon: Ionicons.alertCircle,
              iconColor: c.danger,
              title: context.t('hud.detectError'),
              hint: error,
            )
          else if (widget.faceLost)
            _InfoCard(
              icon: Ionicons.scanOutline,
              iconColor: c.warning,
              title: context.t('hud.noFace'),
              hint: context.t('hud.noFaceHint'),
            ),

          // Bottom panel.
          Glass(
            radius: Radii.xl,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IntrinsicHeight(
                  child: Row(
                    children: [
                      _Stat(
                        label: context.t('hud.ear'),
                        value: metrics.ear.toStringAsFixed(3),
                        color: earColor,
                      ),
                      const _VDivider(),
                      _Stat(
                        label: context.t('hud.perclos'),
                        value: formatPercentage(metrics.perclos, 1),
                        color: perclosColor,
                      ),
                      const _VDivider(),
                      _Stat(
                        label: context.t('hud.blinks'),
                        value: metrics.blinkRate.toString(),
                        color: blinkColor,
                      ),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _expanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: Spacing.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              GaugeBar(
                                label: context.t('hud.eyeAspectRatio'),
                                value: metrics.ear,
                                min: 0,
                                max: 0.4,
                                warningAt: profile.earThreshold * 1.1,
                                dangerAt: profile.earThreshold,
                                invertThresholds: true,
                                precision: 3,
                              ),
                              const SizedBox(height: Spacing.sm),
                              GaugeBar(
                                label: context.t('hud.perclos'),
                                value: metrics.perclos,
                                min: 0,
                                max: 0.4,
                                warningAt: profile.perclosThreshold * 0.7,
                                dangerAt: profile.perclosThreshold,
                                precision: 3,
                              ),
                              const SizedBox(height: Spacing.sm),
                              GaugeBar(
                                label: context.t('hud.headPitch'),
                                value: metrics.headPitch.abs(),
                                min: 0,
                                max: 45,
                                unit: '°',
                                warningAt: 15,
                                dangerAt: 25,
                                precision: 1,
                              ),
                              const SizedBox(height: Spacing.lg),
                              AlertBanner(level: metrics.alertLevel),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: Spacing.sm),
                Pressable(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _expanded
                              ? context.t('hud.hideDetails')
                              : context.t('hud.moreDetails'),
                          style: AppText.label.copyWith(color: c.textSecondary),
                        ),
                        const SizedBox(width: Spacing.xs),
                        AnimatedRotation(
                          turns: _expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 240),
                          child: Icon(
                            Ionicons.chevronDown,
                            size: 15,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 250),
            style: AppText.numeral.copyWith(
              color: color,
              fontSize: 30,
              fontWeight: FontWeight.w400,
              letterSpacing: -1,
            ),
            child: Text(value, maxLines: 1),
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: c.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(
        width: 0.8,
        margin: const EdgeInsets.symmetric(vertical: 6),
        color: context.colors.glassBorder,
      );
}

/// The centred "No face detected" / "Detection error" card.
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.hint,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.86,
      ),
      child: Glass(
        radius: Radii.lg,
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: iconColor),
            ),
            const SizedBox(height: Spacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.h3.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
