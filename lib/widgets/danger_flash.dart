import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../theme/app_colors.dart';
import 'pulse_opacity.dart';

/// Pulsing glow around the screen edges: strong and fast red while in DANGER,
/// a softer amber for WARNING, invisible when SAFE. Leaves the centre (the
/// driver's face and the readouts) clear while staying impossible to miss in
/// peripheral vision. Never intercepts touches. Place it inside a `Stack`
/// (use `Positioned.fill`).
class DangerFlash extends StatelessWidget {
  const DangerFlash({super.key, required this.level});

  final AlertLevel level;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final peak = switch (level) {
      AlertLevel.danger => 1.0,
      AlertLevel.warning => 0.6,
      AlertLevel.safe => null,
    };
    final period = level == AlertLevel.danger
        ? const Duration(milliseconds: 360)
        : const Duration(milliseconds: 700);
    final color = level == AlertLevel.danger ? c.danger : c.warning;

    return IgnorePointer(
      child: PulseOpacity(
        rest: 0,
        peak: peak,
        period: period,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.25,
              colors: [
                color.withValues(alpha: 0.08),
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.75),
              ],
              stops: const [0.25, 0.6, 1],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
