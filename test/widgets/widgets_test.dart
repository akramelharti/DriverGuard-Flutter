import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/models/enums.dart';
import 'package:driverguard/models/fatigue_metrics.dart';
import 'package:driverguard/navigation/app_navigator.dart';
import 'package:driverguard/theme/app_colors.dart';
import 'package:driverguard/widgets/alert_banner.dart';
import 'package:driverguard/widgets/danger_flash.dart';
import 'package:driverguard/widgets/event_timeline_chart.dart';
import 'package:driverguard/widgets/gauge_bar.dart';
import 'package:driverguard/widgets/hud_overlay.dart';
import 'package:driverguard/widgets/panel.dart';
import 'package:driverguard/widgets/pulse_button.dart';
import 'package:driverguard/widgets/pulse_opacity.dart';
import 'package:driverguard/widgets/segmented_control.dart';
import 'package:driverguard/widgets/status_badge.dart';

import '../test_helpers.dart';

Widget _host(Widget child) => Scaffold(body: Center(child: child));

void main() {
  setUpAll(loadTestFonts);

  group('StatusBadge', () {
    testWidgets('shows the translated label for every level, in both languages',
        (tester) async {
      final store = makeStore();
      await tester.pumpWidget(wrapApp(
        store: store,
        child: _host(const Column(children: [
          StatusBadge(level: AlertLevel.safe),
          StatusBadge(level: AlertLevel.warning),
          StatusBadge(level: AlertLevel.danger),
        ])),
      ));
      expect(find.text('Alert'), findsOneWidget);
      expect(find.text('Drowsy'), findsOneWidget);
      expect(find.text('Fatigue'), findsOneWidget);

      store.updateSettings((s) => s.copyWith(language: AppLanguage.fr));
      await tester.pump();
      expect(find.text('Vigilant'), findsOneWidget);
      expect(find.text('Somnolent'), findsOneWidget);
      expect(find.text('Fatigue'), findsOneWidget);
    });

    testWidgets('a custom label replaces the default', (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(const StatusBadge(
          level: AlertLevel.danger,
          label: 'Risk 80 / 100',
          size: BadgeSize.sm,
        )),
      ));
      expect(find.text('Risk 80 / 100'), findsOneWidget);
      expect(find.text('Fatigue'), findsNothing);
    });
  });

  group('GaugeBar', () {
    testWidgets('prints the value with the given precision and unit', (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(const SizedBox(
          width: 300,
          child: GaugeBar(
            label: 'Head pitch',
            value: 12.345,
            max: 45,
            unit: '°',
            precision: 1,
          ),
        )),
      ));
      expect(find.text('Head pitch'), findsOneWidget);
      expect(find.text('12.3°'), findsOneWidget);
    });

    test('fractionOf maps the value into 0..1 and clamps', () {
      const g = GaugeBar(label: 'x', value: 0, min: 0, max: 0.4);
      expect(g.fractionOf(0.2), closeTo(0.5, 1e-9));
      expect(g.fractionOf(-1), 0);
      expect(g.fractionOf(9), 1);
    });

    testWidgets('colours follow warning / danger thresholds (inverted for EAR)',
        (tester) async {
      Future<Color?> valueColor(double value) async {
        await tester.pumpWidget(wrapApp(
          store: makeStore(),
          child: _host(SizedBox(
            width: 300,
            child: GaugeBar(
              label: 'EAR',
              value: value,
              max: 0.4,
              warningAt: 0.275,
              dangerAt: 0.25,
              invertThresholds: true,
              precision: 3,
            ),
          )),
        ));
        final text = tester.widget<Text>(find.text(value.toStringAsFixed(3)));
        return text.style?.color;
      }

      const c = AppColors.dark; // wrapApp uses the dark palette by default
      expect(await valueColor(0.20), c.danger); // below danger threshold
      expect(await valueColor(0.26), c.warning); // between
      expect(await valueColor(0.35), c.safe); // healthy
    });
  });

  group('AlertBanner', () {
    testWidgets('shows label + default message per level', (tester) async {
      Future<void> show(AlertLevel level) => tester.pumpWidget(
            wrapApp(store: makeStore(), child: _host(AlertBanner(level: level))),
          );

      await show(AlertLevel.safe);
      expect(find.text('Normal driving'), findsOneWidget);
      await show(AlertLevel.warning);
      expect(find.text('Eyes closing — stay focused'), findsOneWidget);
      await show(AlertLevel.danger);
      expect(find.text('Pull over immediately'), findsOneWidget);
    });

    testWidgets('a custom message overrides the default', (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(const AlertBanner(level: AlertLevel.safe, message: 'Hi')),
      ));
      expect(find.text('Hi'), findsOneWidget);
      expect(find.text('Normal driving'), findsNothing);
    });
  });

  group('PulseOpacity / DangerFlash', () {
    double opacityOf(WidgetTester tester) => tester
        .widget<Opacity>(find.descendant(
          of: find.byType(PulseOpacity),
          matching: find.byType(Opacity),
        ))
        .opacity;

    testWidgets('rests at the given opacity when there is no peak', (tester) async {
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: PulseOpacity(rest: 0, child: SizedBox()),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacityOf(tester), 0);
    });

    testWidgets('pulses between rest and peak', (tester) async {
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: PulseOpacity(
          rest: 0,
          peak: 0.4,
          period: Duration(milliseconds: 400),
          child: SizedBox(),
        ),
      ));
      final seen = <double>[];
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        seen.add(opacityOf(tester));
      }
      expect(seen.every((v) => v >= 0 && v <= 0.4 + 1e-9), isTrue);
      expect(seen.reduce((a, b) => a > b ? a : b), closeTo(0.4, 0.05));
      expect(seen.reduce((a, b) => a < b ? a : b), lessThan(0.1));
    });

    testWidgets('fades back to rest when the peak is removed', (tester) async {
      Widget build(double? peak) => Directionality(
            textDirection: TextDirection.ltr,
            child: PulseOpacity(
              rest: 0,
              peak: peak,
              period: const Duration(milliseconds: 400),
              child: const SizedBox(),
            ),
          );
      await tester.pumpWidget(build(0.4));
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacityOf(tester), greaterThan(0));

      await tester.pumpWidget(build(null));
      await tester.pump(const Duration(milliseconds: 300)); // > 200 ms fade
      expect(opacityOf(tester), closeTo(0, 1e-6));
    });

    testWidgets('DangerFlash never intercepts touches', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: Scaffold(
          body: Stack(children: [
            Center(
              child: ElevatedButton(onPressed: () => taps++, child: const Text('tap')),
            ),
            const Positioned.fill(child: DangerFlash(level: AlertLevel.danger)),
          ]),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('tap'));
      expect(taps, 1);
    });
  });

  group('SegmentedControl', () {
    testWidgets('highlights the current value and reports taps', (tester) async {
      final picked = <int>[];
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(SegmentedControl<int>(
          value: 1,
          options: const [
            SegmentOption(0, 'Off'),
            SegmentOption(1, '5m'),
            SegmentOption(2, '30m'),
          ],
          onChanged: picked.add,
        )),
      ));
      await tester.tap(find.text('30m'));
      await tester.tap(find.text('Off'));
      expect(picked, [2, 0]);
    });
  });

  group('PulseButton', () {
    testWidgets('fires onPressed; ignores taps when disabled', (tester) async {
      var taps = 0;
      Widget build({required bool disabled}) => wrapApp(
            store: makeStore(),
            child: _host(PulseButton(
              label: 'Start',
              sublabel: 'Tap to monitor',
              disabled: disabled,
              onPressed: () => taps++,
            )),
          );

      await tester.pumpWidget(build(disabled: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Tap to monitor'), findsOneWidget);
      await tester.tap(find.text('Start'));
      expect(taps, 1);

      await tester.pumpWidget(build(disabled: true));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Start'));
      expect(taps, 1);
    });
  });

  group('Panel', () {
    testWidgets('renders the title and child; omits the header without a title',
        (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(const Column(children: [
          Panel(title: 'LAST SESSION', child: Text('body')),
          Panel(child: Text('headless')),
        ])),
      ));
      expect(find.text('LAST SESSION'), findsOneWidget);
      expect(find.text('body'), findsOneWidget);
      expect(find.text('headless'), findsOneWidget);
    });
  });

  group('EventTimelineChart', () {
    testWidgets('shows a placeholder without events', (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(const SizedBox(
          width: 300,
          child: EventTimelineChart(events: [], sessionStartMs: 0, sessionEndMs: 1000),
        )),
      ));
      expect(find.text('No events recorded'), findsOneWidget);
    });

    testWidgets('paints events without errors', (tester) async {
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: _host(SizedBox(
          width: 320,
          child: EventTimelineChart(
            events: [
              event(type: EventType.drowsy, timestamp: 1000),
              event(type: EventType.fatigue, timestamp: 5000),
            ],
            sessionStartMs: 0,
            sessionEndMs: 10000,
          ),
        )),
      ));
      expect(tester.takeException(), isNull);
      expect(find.descendant(
        of: find.byType(EventTimelineChart),
        matching: find.byType(CustomPaint),
      ), findsWidgets);
    });

    test('pointFor places FATIGUE on the top row and DROWSY in the middle', () {
      const size = Size(300, 180);
      // plot area: x 64..292, y 16..152
      final fatigue = TimelinePainter.pointFor(
        type: EventType.fatigue,
        timestampMs: 0,
        sessionStartMs: 0,
        sessionEndMs: 1000,
        size: size,
      );
      expect(fatigue.dx, 64);
      expect(fatigue.dy, 16);

      final drowsy = TimelinePainter.pointFor(
        type: EventType.drowsy,
        timestampMs: 1000,
        sessionStartMs: 0,
        sessionEndMs: 1000,
        size: size,
      );
      expect(drowsy.dx, 292);
      expect(drowsy.dy, closeTo(16 + 0.5 * 136, 1e-9));
    });

    test('a zero-length session does not divide by zero', () {
      final p = TimelinePainter.pointFor(
        type: EventType.drowsy,
        timestampMs: 5,
        sessionStartMs: 5,
        sessionEndMs: 5,
        size: const Size(300, 180),
      );
      expect(p.dx.isFinite, isTrue);
    });
  });

  group('HUDOverlay', () {
    Widget hud({
      FatigueMetrics? metrics,
      bool faceLost = false,
      String? error,
      int elapsedMs = 65000,
    }) =>
        Scaffold(
          body: Stack(children: [
            Positioned.fill(
              child: HUDOverlay(
                metrics: metrics ??
                    const FatigueMetrics(
                      ear: 0.2347,
                      perclos: 0.123,
                      blinkRate: 12,
                      headPitch: -20,
                      headYaw: 0,
                      alertLevel: AlertLevel.warning,
                    ),
                elapsedMs: elapsedMs,
                sensitivity: Sensitivity.medium,
                faceLost: faceLost,
                detectError: error,
              ),
            ),
          ]),
        );

    testWidgets('shows the timer, status and live readouts', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(store: makeStore(), child: hud()));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('00:01:05'), findsOneWidget);
      expect(find.text('Drowsy'), findsOneWidget); // status badge
      expect(find.text('0.235'), findsOneWidget); // EAR (3 decimals)
      expect(find.text('12.3%'), findsOneWidget); // PERCLOS
      expect(find.text('12'), findsOneWidget); // blinks / min
      expect(find.text('More details'), findsOneWidget);
      expect(find.text('Eye aspect ratio'), findsNothing);
    });

    testWidgets('"More details" expands the gauges and banner', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(store: makeStore(), child: hud()));
      await tester.tap(find.text('More details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Hide details'), findsOneWidget);
      expect(find.text('Eye aspect ratio'), findsOneWidget);
      expect(find.text('Head pitch'), findsOneWidget);
      expect(find.text('20.0°'), findsOneWidget); // |pitch|
      expect(find.text('Eyes closing — stay focused'), findsOneWidget);

      await tester.tap(find.text('Hide details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Eye aspect ratio'), findsNothing);
    });

    testWidgets('shows the "no face" card, and an error card that wins over it',
        (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(store: makeStore(), child: hud(faceLost: true)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('No face detected'), findsOneWidget);
      expect(find.text('Center your head in the frame'), findsOneWidget);

      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        child: hud(faceLost: true, error: 'Camera failed'),
      ));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Detection error'), findsOneWidget);
      expect(find.text('Camera failed'), findsOneWidget);
      expect(find.text('No face detected'), findsNothing);
    });
  });

  group('RouteTracker', () {
    testWidgets('knows whether the Monitor route is open', (tester) async {
      final tracker = RouteTracker();
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        observers: [tracker],
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => const Scaffold(body: Text('monitor page')),
        ),
        child: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.monitor),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      expect(tracker.isMonitorOpen, isFalse);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('monitor page'), findsOneWidget);
      expect(tracker.isMonitorOpen, isTrue);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();
      expect(tracker.isMonitorOpen, isFalse);
    });
  });
}
