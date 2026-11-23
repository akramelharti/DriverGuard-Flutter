import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../engine/fatigue_engine.dart';
import '../i18n/i18n.dart';
import '../models/fatigue_metrics.dart';
import '../services/alert_system.dart';
import '../services/session_logger.dart';
import '../services/sync_service.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/camera_view.dart';
import '../widgets/danger_flash.dart';
import '../widgets/glass.dart';
import '../widgets/hud_overlay.dart';
import '../widgets/pressable.dart';

/// The live monitoring screen (port of `MonitorScreen.tsx`): full-screen front
/// camera + HUD, red/amber flash, and Mute / End controls. Keeps the
/// screen awake and hides the status bar while active.
class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  late final SessionStore _store;
  late final FatigueEngine _engine;
  late final AlertSystem _alerts;
  late final SessionLogger _logger;

  double _blinkRateSum = 0;
  int _blinkRateCount = 0;
  double _maxPerclos = 0;
  bool _ended = false;
  bool _confirmingExit = false;

  @override
  void initState() {
    super.initState();
    _store = context.read<SessionStore>();
    final sync = context.read<SyncService>();

    _engine = FatigueEngine(store: _store)..onMetrics = _onMetrics;
    _logger = SessionLogger(store: _store, syncSessions: sync.syncAllSessions);
    _alerts = AlertSystem(store: _store, requestRationale: _askRationale);

    // Full-screen, screen on.
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    unawaited(WakelockPlus.enable());

    _logger.start();
    unawaited(_alerts.init());
  }

  /// Runs for every analysed frame that contained a face: raise / clear the
  /// alert and update the session totals (the RN `useEffect([metrics])`).
  void _onMetrics(FatigueMetrics m) {
    _alerts.triggerAlert(m.alertLevel);
    _logger.recordMetrics(m);
    _blinkRateSum += m.blinkRate;
    _blinkRateCount += 1;
    if (m.perclos > _maxPerclos) {
      _maxPerclos = m.perclos;
    }
  }

  Future<bool> _askRationale(String title, String message) async {
    if (!mounted) {
      return false;
    }
    return showConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: context.tr('common.allow'),
      cancelLabel: context.tr('common.notNow'),
    );
  }

  /// Finalises the session (risk score, history, cloud sync).
  void _endSession() {
    if (_ended) {
      return;
    }
    _ended = true;
    _alerts.cancelAlert();
    final avgBlink =
        _blinkRateCount > 0 ? _blinkRateSum / _blinkRateCount : 0.0;
    _logger.stop(
      averageBlinkRate: avgBlink,
      averageEar: _engine.averageEar,
      maxPerclos: _maxPerclos,
    );
    _engine.reset();
  }

  Future<void> _handleExit() async {
    if (_confirmingExit) {
      return;
    }
    _confirmingExit = true;
    try {
      final end = await showConfirmDialog(
        context,
        title: context.tr('monitor.endTitle'),
        message: context.tr('monitor.endBody'),
        confirmLabel: context.tr('monitor.end'),
        cancelLabel: context.tr('common.cancel'),
        destructive: true,
      );
      if (!end || !mounted) {
        return;
      }
      _endSession();
      Navigator.of(context).pop();
    } finally {
      _confirmingExit = false;
    }
  }

  @override
  void dispose() {
    _engine.onMetrics = null;
    // If the screen is torn down without the user ending the session (e.g. the
    // route is removed), still close the session so history / flags stay right.
    if (!_ended && _store.currentSession != null) {
      _endSession();
    }
    unawaited(_alerts.dispose());
    _logger.dispose();
    _engine.dispose();
    unawaited(WakelockPlus.disable());
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleExit());
        }
      },
      child: Scaffold(
        backgroundColor: c.background,
        body: Stack(
          children: [
            // Built once; never rebuilt by the ~10 fps HUD updates below.
            Positioned.fill(
              child: CameraView(
                onFrame: _engine.consume,
                onError: _engine.reportError,
              ),
            ),
            Positioned.fill(
              child: ListenableBuilder(
                listenable: Listenable.merge([_engine, _logger, _store]),
                builder: (context, _) => Stack(
                  children: [
                    Positioned.fill(
                      child: DangerFlash(level: _engine.metrics.alertLevel),
                    ),
                    Positioned.fill(
                      child: HUDOverlay(
                        metrics: _engine.metrics,
                        elapsedMs: _logger.elapsedMs,
                        sensitivity: _store.settings.sensitivity,
                        faceLost: _engine.faceLost,
                        detectError: _engine.detectError,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: SafeArea(
                        top: false,
                        child: _ControlBar(
                          isMuted: _store.isMuted,
                          onToggleMute: () => _store.setMuted(!_store.isMuted),
                          onEnd: _handleExit,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ControlBar extends StatelessWidget {
  const _ControlBar({
    required this.isMuted,
    required this.onToggleMute,
    required this.onEnd,
  });

  final bool isMuted;
  final VoidCallback onToggleMute;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.sm,
        Spacing.lg,
        Spacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: _CtrlButton(
              icon: isMuted ? Ionicons.volumeMute : Ionicons.volumeHigh,
              label: isMuted
                  ? context.t('monitor.muted')
                  : context.t('monitor.mute'),
              color: isMuted ? c.warning : c.textPrimary,
              active: isMuted,
              onTap: onToggleMute,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Pressable(
              onTap: onEnd,
              pressedScale: 0.94,
              child: Container(
                height: _CtrlButton.height,
                decoration: BoxDecoration(
                  color: c.danger,
                  borderRadius: BorderRadius.circular(Radii.lg),
                  boxShadow: [
                    BoxShadow(
                      color: c.danger.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Ionicons.stop, size: 20, color: Colors.white),
                    const SizedBox(height: 4),
                    Text(
                      context.t('monitor.end'),
                      style: AppText.label.copyWith(color: Colors.white, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted-glass control; takes a soft tint of [color] while [active].
class _CtrlButton extends StatelessWidget {
  const _CtrlButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.active,
    required this.onTap,
  });

  static const double height = 68;

  final IconData icon;
  final String label;
  final Color color;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.94,
      child: Glass(
        radius: Radii.lg,
        tint: active ? color.withValues(alpha: 0.22) : null,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(color: color, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
