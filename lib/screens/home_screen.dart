import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../models/drive_session.dart';
import '../models/enums.dart';
import '../navigation/app_navigator.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format_time.dart';
import '../widgets/large_title_scroll.dart';
import '../widgets/list_row.dart';
import '../widgets/panel.dart';
import '../widgets/pulse_button.dart';
import '../widgets/stat_tile.dart';
import '../widgets/status_badge.dart';

/// Risk score -> alert level used for badges (same thresholds as the RN app).
AlertLevel deriveLevel(int riskScore) => riskScore >= 60
    ? AlertLevel.danger
    : (riskScore >= 30 ? AlertLevel.warning : AlertLevel.safe);

/// Home: today's date, the start ("ignition") button, totals and a summary of
/// the most recent session.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final store = context.watch<SessionStore>();
    final last = store.lastSession;
    final history = store.history;
    final locale = store.settings.language.wire;
    final totalEvents = history.fold<int>(0, (sum, s) => sum + s.events.length);

    return LargeTitleScrollView(
      eyebrow: formatLongDate(DateTime.now(), locale),
      title: 'DriverGuard',
      subtitle: context.t('home.subtitle'),
      children: [
        const _HeroCard(),
        const SizedBox(height: Spacing.xl),
        SectionLabel(context.t('home.overview')),
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Ionicons.carSportOutline,
                value: '${history.length}',
                label: context.t('home.totalSessions'),
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: StatTile(
                icon: Ionicons.pulseOutline,
                color: c.warning,
                value: '$totalEvents',
                label: context.t('home.totalEvents'),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.xl),
        Panel(
          title: context.t('home.lastSession'),
          child: last == null
              ? const _NoSessionYet()
              : _LastSession(session: last, locale: locale),
        ),
      ],
    );
  }
}

/// The start button on a card with a soft accent glow behind it.
class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(Spacing.lg, Spacing.xs, Spacing.lg, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.xl),
        // A faint halo right behind the button; the rest stays plain card.
        gradient: RadialGradient(
          center: const Alignment(0, -0.32),
          radius: 0.7,
          // Both stops opaque: interpolating from a translucent accent to an
          // opaque card would muddy the midpoint into brown.
          colors: [
            Color.alphaBlend(
              c.accent.withValues(alpha: context.isDark ? 0.13 : 0.08),
              c.card,
            ),
            c.card,
          ],
        ),
      ),
      child: Column(
        children: [
          PulseButton(
            label: context.t('home.start'),
            sublabel: context.t('home.startSub'),
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.monitor),
          ),
          const SizedBox(height: Spacing.lg + 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: c.fill.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Ionicons.lockClosed, size: 12, color: c.textSecondary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    context.t('settings.footerTagline'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: c.textSecondary,
                      fontSize: 12,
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

class _NoSessionYet extends StatelessWidget {
  const _NoSessionYet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.md),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
            child: Icon(Ionicons.timeOutline, size: 24, color: c.textMuted),
          ),
          const SizedBox(height: Spacing.md),
          Text(
            context.t('home.noSessions'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _LastSession extends StatelessWidget {
  const _LastSession({required this.session, required this.locale});

  final DriveSession session;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final level = deriveLevel(session.riskScore);
    final levelColor = c.alert(level);
    final fatigueCount =
        session.events.where((e) => e.type == EventType.fatigue).length;
    final drowsyCount =
        session.events.where((e) => e.type == EventType.drowsy).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${session.riskScore}',
                        style: AppText.numeral.copyWith(
                          color: c.textPrimary,
                          fontSize: 48,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ 100',
                        style: AppText.caption.copyWith(color: c.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.t('home.riskScore'),
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: StatusBadge(level: level),
            ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        _ScoreBar(fraction: session.riskScore / 100, color: levelColor),
        const SizedBox(height: Spacing.sm),
        RowGroup(
          children: [
            KeyValueRow(
              label: context.t('home.started'),
              value: formatShortDateTime(session.startedAt, locale),
            ),
            KeyValueRow(
              label: context.t('home.duration'),
              value: formatDuration(session.durationMs),
            ),
            KeyValueRow(
              label: context.t('home.drowsyEvents'),
              value: '$drowsyCount',
            ),
            KeyValueRow(
              label: context.t('home.fatigueEvents'),
              value: '$fatigueCount',
              valueColor: fatigueCount > 0 ? c.danger : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 6,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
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
              tween: Tween<double>(begin: 0, end: fraction.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, f, _) => Container(
                width: constraints.maxWidth * f,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
