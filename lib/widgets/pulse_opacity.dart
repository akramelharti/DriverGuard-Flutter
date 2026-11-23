import 'package:flutter/material.dart';

/// Opacity that either rests at [rest] or — when [peak] is set — pulses between
/// the value it had when the pulse started and [peak], easing in/out every
/// [period]. Replaces the Reanimated
/// `withRepeat(withTiming(peak, {duration, easing: inOut(quad)}), -1, true)`
/// used by `AlertBanner` and `DangerFlash`; going back to rest fades there in
/// 200 ms (`withTiming(rest, {duration: 200})`).
class PulseOpacity extends StatefulWidget {
  const PulseOpacity({
    super.key,
    required this.rest,
    required this.child,
    this.peak,
    this.period = const Duration(milliseconds: 800),
  });

  final double rest;
  final double? peak;
  final Duration period;
  final Widget child;

  @override
  State<PulseOpacity> createState() => _PulseOpacityState();
}

class _PulseOpacityState extends State<PulseOpacity>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late Tween<double> _tween;
  double _current = 0;

  @override
  void initState() {
    super.initState();
    _current = widget.rest;
    _tween = Tween<double>(begin: _current, end: _current);
    _configure();
  }

  @override
  void didUpdateWidget(PulseOpacity old) {
    super.didUpdateWidget(old);
    if (old.rest != widget.rest ||
        old.peak != widget.peak ||
        old.period != widget.period) {
      _configure();
    }
  }

  void _configure() {
    final start = _current;
    final peak = widget.peak;
    if (peak == null) {
      _tween = Tween<double>(begin: start, end: widget.rest);
      _controller
        ..stop()
        ..duration = const Duration(milliseconds: 200)
        ..forward(from: 0);
    } else {
      _tween = Tween<double>(begin: start, end: peak);
      _controller
        ..stop()
        ..duration = widget.period
        ..value = 0
        ..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        _current = _tween.transform(
          Curves.easeInOutQuad.transform(_controller.value),
        );
        return Opacity(opacity: _current.clamp(0.0, 1.0), child: child);
      },
    );
  }
}
