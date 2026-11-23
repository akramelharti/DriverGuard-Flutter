import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Slim horizontal gauge with an animated fill and a small threshold tick.
/// When both [warningAt] and [dangerAt] are given the fill turns
/// safe -> warning -> danger; [invertThresholds] flips the comparison for
/// "lower is worse" metrics such as EAR.
class GaugeBar extends StatelessWidget {
  const GaugeBar({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    this.max = 1,
    this.unit = '',
    this.color,
    this.warningAt,
    this.dangerAt,
    this.invertThresholds = false,
    this.precision = 2,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final Color? color;
  final double? warningAt;
  final double? dangerAt;
  final bool invertThresholds;
  final int precision;

  /// 0..1 position of [v] between [min] and [max] (clamped).
  double fractionOf(double v) {
    final clamped = v.clamp(min, max);
    return (clamped - min) / (max - min);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    var activeColor = color ?? c.accent;
    final warn = warningAt;
    final danger = dangerAt;
    if (warn != null && danger != null) {
      final isDanger = invertThresholds ? value < danger : value > danger;
      final isWarn = invertThresholds ? value < warn : value > warn;
      activeColor = isDanger ? c.danger : (isWarn ? c.warning : c.safe);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                ),
                Text(
                  '${value.toStringAsFixed(precision)}$unit',
                  style: AppText.label.copyWith(
                    color: activeColor,
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 6,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.fill,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: fractionOf(value)),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      builder: (context, fraction, _) => Container(
                        width: w * fraction,
                        decoration: BoxDecoration(
                          color: activeColor,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                    ),
                    if (danger != null)
                      Positioned(
                        left: (w * fractionOf(danger) - 1).clamp(0, w - 2),
                        top: -3,
                        bottom: -3,
                        child: Container(
                          width: 2,
                          decoration: BoxDecoration(
                            color: c.textSecondary.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
