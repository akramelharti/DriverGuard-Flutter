import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../models/drive_session.dart';
import '../models/enums.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format_time.dart';
import '../utils/report_exporter.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/event_timeline_chart.dart';
import '../widgets/large_title_scroll.dart';
import '../widgets/list_row.dart';
import '../widgets/panel.dart';
import '../widgets/pill_button.dart';
import '../widgets/risk_ring.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_badge.dart';
import 'home_screen.dart' show deriveLevel;

/// Key of the "clear history" button (used by tests).
const ValueKey<String> kClearHistoryKey = ValueKey('clear-history');

/// Session analytics: risk ring, metric tiles, timeline chart, report export
/// and the history list.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  DriveSession? _selected;
  DriveSession? _lastSeen;
  bool _initialised = false;

  Future<void> _export() async {
    final selected = _selected;
    if (selected == null) {
      return;
    }
    try {
      await exportSessionReport(selected);
    } catch (e) {
      if (!mounted) {
        return;
      }
      await showMessageDialog(
        context,
        title: context.tr('stats.exportFail'),
        message: e.toString(),
        okLabel: 'OK',
      );
    }
  }

  Future<void> _clear() async {
    final store = context.read<SessionStore>();
    final confirmed = await showConfirmDialog(
      context,
      title: context.tr('stats.clearTitle'),
      message: context.tr('stats.clearBody'),
      confirmLabel: context.tr('stats.clear'),
      cancelLabel: context.tr('common.cancel'),
      destructive: true,
    );
    if (confirmed) {
      store.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final store = context.watch<SessionStore>();
    final history = store.history;
    final last = store.lastSession;
    final locale = store.settings.language.wire;

    // `useEffect(() => setSelected(lastSession), [lastSession])`: whenever the
    // newest session changes, select it again.
    if (!_initialised || !identical(last, _lastSeen)) {
      _initialised = true;
      _lastSeen = last;
      _selected = last;
    }
    final selected = _selected;

    if (selected == null) {
      return LargeTitleScrollView(
        eyebrow: context.t('stats.eyebrow'),
        title: context.t('stats.title'),
        children: const [_EmptyStats()],
      );
    }

    final level = deriveLevel(selected.riskScore);
    final drowsyCount =
        selected.events.where((e) => e.type == EventType.drowsy).length;
    final fatigueCount =
        selected.events.where((e) => e.type == EventType.fatigue).length;
    final sessionEnd = selected.endedAt ?? selected.startedAt + selected.durationMs;
    final shown = history.length < 10 ? history.length : 10;

    return LargeTitleScrollView(
      eyebrow: context.t('stats.eyebrow'),
      title: context.t('stats.title'),
      children: [
        // ---- Risk hero ----
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Row(
            children: [
              RiskRing(
                key: ValueKey(selected.id),
                score: selected.riskScore,
                color: c.alert(level),
                size: 128,
                stroke: 11,
                semanticsLabel:
                    context.t('stats.risk', {'score': selected.riskScore}),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('home.riskScore'),
                      style: AppText.h3.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: Spacing.sm),
                    StatusBadge(level: level),
                    const SizedBox(height: Spacing.md),
                    Text(
                      formatShortDateTime(selected.startedAt, locale),
                      style: AppText.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ---- Metrics ----
        const SizedBox(height: Spacing.xl),
        SectionLabel(context.t('stats.metrics')),
        _TileGrid(
          tiles: [
            StatTile(
              value: '${selected.events.length}',
              label: context.t('stats.totalAlerts'),
              color: c.accent,
            ),
            StatTile(
              value: '$drowsyCount',
              label: context.t('stats.drowsy'),
              color: c.warning,
            ),
            StatTile(
              value: '$fatigueCount',
              label: context.t('stats.fatigue'),
              color: c.danger,
            ),
            StatTile(
              value: selected.averageBlinkRate.toStringAsFixed(1),
              label: context.t('stats.avgBlink'),
            ),
            StatTile(
              value: selected.averageEar.toStringAsFixed(3),
              label: context.t('stats.avgEar'),
            ),
            StatTile(
              value: formatPercentage(selected.maxPerclos),
              label: context.t('stats.maxPerclos'),
            ),
          ],
        ),

        // ---- Timeline ----
        const SizedBox(height: Spacing.xl),
        Panel(
          title: context.t('stats.timeline'),
          padding: const EdgeInsets.fromLTRB(12, 18, 16, 14),
          child: EventTimelineChart(
            events: selected.events,
            sessionStartMs: selected.startedAt,
            sessionEndMs: sessionEnd,
            height: 150,
          ),
        ),

        // ---- Session details ----
        const SizedBox(height: Spacing.xl),
        Panel(
          title: context.t('stats.session'),
          padding: const EdgeInsets.symmetric(horizontal: Spacing.lg, vertical: 2),
          child: RowGroup(
            children: [
              KeyValueRow(
                label: context.t('home.started'),
                value: formatDatePattern(
                  DateTime.fromMillisecondsSinceEpoch(selected.startedAt),
                  'd MMM y · HH:mm:ss',
                  locale,
                ),
              ),
              KeyValueRow(
                label: context.t('home.duration'),
                value: formatDuration(selected.durationMs),
              ),
              KeyValueRow(
                label: context.t('stats.id'),
                value: selected.id,
                valueColor: c.textMuted,
              ),
            ],
          ),
        ),

        // ---- Actions ----
        const SizedBox(height: Spacing.lg),
        Row(
          children: [
            Expanded(
              child: PillButton(
                label: context.t('stats.export'),
                icon: Ionicons.shareOutline,
                onPressed: _export,
              ),
            ),
            const SizedBox(width: Spacing.md),
            CircleIconButton(
              key: kClearHistoryKey,
              icon: Ionicons.trashOutline,
              color: c.danger,
              background: c.dangerSoft,
              tooltip: context.t('stats.clear'),
              onPressed: _clear,
            ),
          ],
        ),

        // ---- History ----
        if (history.length > 1) ...[
          const SizedBox(height: Spacing.xl),
          Panel(
            title: context.t('stats.previous', {'n': history.length}),
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (var i = 0; i < shown; i++)
                  _HistoryRow(
                    session: history[i],
                    locale: locale,
                    isActive: history[i].id == selected.id,
                    onTap: () => setState(() => _selected = history[i]),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyStats extends StatelessWidget {
  const _EmptyStats();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: Spacing.sm),
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 40),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
            child: Icon(Ionicons.barChart, size: 30, color: c.accent),
          ),
          const SizedBox(height: Spacing.lg),
          Text(
            context.t('stats.noData'),
            textAlign: TextAlign.center,
            style: AppText.h2.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            context.t('stats.noDataHint'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Two-column grid of tiles.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - Spacing.md) / 2;
        return Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.md,
          children: [
            for (final t in tiles) SizedBox(width: width, child: t),
          ],
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.session,
    required this.locale,
    required this.isActive,
    required this.onTap,
  });

  final DriveSession session;
  final String locale;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final level = deriveLevel(session.riskScore);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            color: isActive ? c.fill : Colors.transparent,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Row(
            children: [
              IconWell(icon: Ionicons.carSport, color: c.alert(level), size: 38),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatShortDateTime(session.startedAt, locale),
                      style: AppText.bodyMedium.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDuration(session.durationMs)} · '
                      '${session.events.length == 1 ? context.t('stats.eventMeta') : context.t('stats.eventsMeta', {'n': session.events.length})}',
                      style: AppText.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.sm),
              StatusBadge(level: level, size: BadgeSize.sm),
            ],
          ),
        ),
      ),
    );
  }
}
