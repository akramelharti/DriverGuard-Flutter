import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';

import '../i18n/i18n.dart';
import '../models/drowsiness_event.dart';
import '../models/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Drowsiness timeline: one dot per event, FATIGUE on the top lane and DROWSY
/// on the middle lane, over the session's duration. Drawn with a
/// [CustomPainter]; same geometry as the original chart.
class EventTimelineChart extends StatelessWidget {
  const EventTimelineChart({
    super.key,
    required this.events,
    required this.sessionStartMs,
    required this.sessionEndMs,
    this.height = 180,
  });

  final List<DrowsinessEvent> events;
  final int sessionStartMs;
  final int sessionEndMs;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (events.isEmpty) {
      return SizedBox(
        height: height * 0.7,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Ionicons.checkmarkCircleOutline, size: 28, color: c.safe),
              const SizedBox(height: Spacing.sm),
              Text(
                context.t('stats.noEvents'),
                style: AppText.caption.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
      );
    }
    final dangerLabel = context.t('alert.DANGER.label');
    final warningLabel = context.t('alert.WARNING.label');
    return LayoutBuilder(
      builder: (context, constraints) => CustomPaint(
        size: Size(constraints.maxWidth, height),
        painter: TimelinePainter(
          events: events,
          sessionStartMs: sessionStartMs,
          sessionEndMs: sessionEndMs,
          colors: c,
          dangerLabel: dangerLabel,
          warningLabel: warningLabel,
        ),
      ),
    );
  }
}

class TimelinePainter extends CustomPainter {
  TimelinePainter({
    required this.events,
    required this.sessionStartMs,
    required this.sessionEndMs,
    required this.colors,
    required this.dangerLabel,
    required this.warningLabel,
  });

  final List<DrowsinessEvent> events;
  final int sessionStartMs;
  final int sessionEndMs;
  final AppColors colors;
  final String dangerLabel;
  final String warningLabel;

  static const double padTop = 16;
  static const double padRight = 8;
  static const double padBottom = 28;
  static const double padLeft = 64;

  /// Where an event of [type] at [timestampMs] lands, in canvas coordinates.
  static Offset pointFor({
    required EventType type,
    required int timestampMs,
    required int sessionStartMs,
    required int sessionEndMs,
    required Size size,
  }) {
    final plotW = size.width - padLeft - padRight;
    final plotH = size.height - padTop - padBottom;
    final span = math.max(sessionEndMs - sessionStartMs, 1);
    final frac = (timestampMs - sessionStartMs) / span;
    final yLevel = type == EventType.fatigue ? 1.0 : 0.5;
    return Offset(padLeft + frac * plotW, padTop + (1 - yLevel) * plotH);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plotW = size.width - padLeft - padRight;
    final plotH = size.height - padTop - padBottom;
    final span = math.max(sessionEndMs - sessionStartMs, 1);

    // Lanes: a soft rounded track per level, label on the left.
    final lanes = [
      (level: 1.0, label: dangerLabel, color: colors.danger),
      (level: 0.5, label: warningLabel, color: colors.warning),
    ];
    for (final lane in lanes) {
      final y = padTop + (1 - lane.level) * plotH;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(padLeft - 6, y - 11, plotW + 12, 22),
          const Radius.circular(11),
        ),
        Paint()..color = colors.fill,
      );
      _text(
        canvas,
        lane.label,
        x: padLeft - 14,
        baseline: y + 4,
        anchor: _Anchor.end,
        style: TextStyle(
          fontFamily: 'Inter',
          color: colors.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    // Baseline + time ticks (seconds since the session started).
    final axisY = padTop + plotH + 6;
    canvas.drawLine(
      Offset(padLeft, axisY),
      Offset(padLeft + plotW, axisY),
      Paint()
        ..color = colors.separator
        ..strokeWidth = 1,
    );
    for (final frac in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final x = padLeft + frac * plotW;
      final seconds = (frac * (span / 1000)).round();
      _text(
        canvas,
        '${seconds}s',
        x: x,
        baseline: size.height - 6,
        anchor: frac == 0
            ? _Anchor.start
            : (frac == 1 ? _Anchor.end : _Anchor.middle),
        style: TextStyle(
          fontFamily: 'Inter',
          color: colors.textMuted,
          fontSize: 10.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }

    final points = [
      for (final e in events)
        (
          offset: pointFor(
            type: e.type,
            timestampMs: e.timestamp,
            sessionStartMs: sessionStartMs,
            sessionEndMs: sessionEndMs,
            size: size,
          ),
          type: e.type,
        ),
    ];

    // Connecting line.
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.offset.dx, points.first.offset.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.offset.dx, p.offset.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors.textMuted.withValues(alpha: 0.45)
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Event dots: soft halo + solid core with a ring in the card colour.
    for (final p in points) {
      final color = p.type == EventType.fatigue ? colors.danger : colors.warning;
      canvas.drawCircle(p.offset, 9, Paint()..color = color.withValues(alpha: 0.18));
      canvas.drawCircle(p.offset, 5, Paint()..color = color);
      canvas.drawCircle(
        p.offset,
        5,
        Paint()
          ..color = colors.card
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
    }
  }

  /// Draws [text] with its alphabetic baseline at [baseline] (SVG semantics).
  void _text(
    Canvas canvas,
    String text, {
    required double x,
    required double baseline,
    required _Anchor anchor,
    required TextStyle style,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final dx = switch (anchor) {
      _Anchor.start => x,
      _Anchor.middle => x - painter.width / 2,
      _Anchor.end => x - painter.width,
    };
    painter.paint(canvas, Offset(dx, baseline - ascent));
  }

  @override
  bool shouldRepaint(TimelinePainter old) =>
      old.events != events ||
      old.sessionStartMs != sessionStartMs ||
      old.sessionEndMs != sessionEndMs ||
      old.colors != colors ||
      old.dangerLabel != dangerLabel ||
      old.warningLabel != warningLabel;
}

enum _Anchor { start, middle, end }
