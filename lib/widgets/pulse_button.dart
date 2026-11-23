import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

/// The big round "Start" control, styled like a car's ignition button: a solid
/// accent disc with soft ripples radiating out of it, and the label below.
/// The whole block (disc + texts) is one tap target.
class PulseButton extends StatefulWidget {
  const PulseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.sublabel = 'Tap to begin',
    this.icon = Ionicons.play,
    this.color,
    this.disabled = false,
  });

  final String label;
  final String sublabel;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;
  final bool disabled;

  /// Side of the square the ripples spread across.
  static const double size = 228;

  /// Diameter of the solid disc.
  static const double discSize = 128;

  @override
  State<PulseButton> createState() => _PulseButtonState();
}

class _PulseButtonState extends State<PulseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PulseButton old) {
    super.didUpdateWidget(old);
    if (old.disabled != widget.disabled) {
      _sync();
    }
  }

  void _sync() {
    if (widget.disabled) {
      _ripple
        ..stop()
        ..value = 0;
    } else {
      _ripple.repeat();
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = widget.disabled ? c.fill : (widget.color ?? c.accent);
    final iconColor = widget.disabled ? c.textMuted : c.onAccent;

    return Pressable(
      onTap: widget.disabled ? null : widget.onPressed,
      pressedScale: 0.95,
      semanticLabel: widget.label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: PulseButton.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!widget.disabled)
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _ripple,
                      builder: (context, _) => Stack(
                        alignment: Alignment.center,
                        children: [
                          for (var i = 0; i < 3; i++)
                            _Ripple(
                              t: (_ripple.value + i / 3) % 1,
                              color: accent,
                            ),
                        ],
                      ),
                    ),
                  ),
                Container(
                  width: PulseButton.discSize,
                  height: PulseButton.discSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: widget.disabled
                        ? null
                        : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(accent, Colors.white, 0.18)!,
                              accent,
                            ],
                          ),
                    color: widget.disabled ? accent : null,
                    boxShadow: widget.disabled
                        ? null
                        : [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.30),
                              blurRadius: 30,
                              offset: const Offset(0, 12),
                            ),
                          ],
                  ),
                  child: Icon(widget.icon, size: 46, color: iconColor),
                ),
              ],
            ),
          ),
          Text(
            widget.label,
            textAlign: TextAlign.center,
            style: AppText.h2.copyWith(
              color: widget.disabled ? c.textMuted : c.textPrimary,
            ),
          ),
          const SizedBox(height: Spacing.xxs),
          Text(
            widget.sublabel,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// One expanding, fading ring; [t] runs 0 -> 1 over its life.
class _Ripple extends StatelessWidget {
  const _Ripple({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final eased = Curves.easeOutCubic.transform(t);
    final d = lerpDouble(PulseButton.discSize, PulseButton.size, eased)!;
    final fade = (1 - t) * (1 - t);
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.035 * fade),
        border: Border.all(
          color: color.withValues(alpha: 0.45 * fade),
          width: 1.2,
        ),
      ),
    );
  }
}
