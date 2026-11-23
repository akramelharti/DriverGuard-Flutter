import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// One UI–style page: a tall header with a big title (plus an optional small
/// eyebrow above it and a subtitle below) that smoothly shrinks into a compact
/// bar as the content scrolls up. The title is a single widget that is scaled
/// and moved, so it exists exactly once in the tree.
class LargeTitleScrollView extends StatelessWidget {
  const LargeTitleScrollView({
    super.key,
    required this.title,
    required this.children,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(Spacing.lg, Spacing.xs, Spacing.lg, 0),
    this.keyboardDismissOnDrag = false,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final EdgeInsets padding;

  /// Hide the keyboard as soon as the user scrolls (pages with text fields).
  final bool keyboardDismissOnDrag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    return ColoredBox(
      color: c.background,
      child: CustomScrollView(
        keyboardDismissBehavior: keyboardDismissOnDrag
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : ScrollViewKeyboardDismissBehavior.manual,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _LargeTitleHeader(
              title: title,
              eyebrow: eyebrow,
              subtitle: subtitle,
              trailing: trailing,
              topInset: media.padding.top,
              colors: c,
              textScale: media.textScaler.scale(1),
            ),
          ),
          SliverPadding(
            padding: padding.copyWith(
              bottom: padding.bottom + media.padding.bottom + Spacing.xxl,
            ),
            // Pages are short, so build everything at once: entrance
            // animations don't replay when scrolled back into view, and text
            // fields keep their focus/drafts wherever they are.
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LargeTitleHeader extends SliverPersistentHeaderDelegate {
  _LargeTitleHeader({
    required this.title,
    required this.eyebrow,
    required this.subtitle,
    required this.trailing,
    required this.topInset,
    required this.colors,
    required this.textScale,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final double topInset;
  final AppColors colors;
  final double textScale;

  static const double _toolbar = 56;
  static const double _collapsedScale = 0.62;

  double get _titleHeight => 36 * textScale;
  double get _eyebrowHeight => eyebrow == null ? 0 : 22 * textScale;
  double get _subtitleHeight => subtitle == null ? 0 : 46 * textScale;

  @override
  double get minExtent => topInset + _toolbar;

  @override
  double get maxExtent =>
      topInset + 72 + _eyebrowHeight + _titleHeight + _subtitleHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final range = math.max(maxExtent - minExtent, 1);
    final t = (shrinkOffset / range).clamp(0.0, 1.0);
    final fade = (1 - t * 2.2).clamp(0.0, 1.0);

    // Title bottom: above the subtitle when expanded, centred in the bar when
    // collapsed.
    final expandedBottom = Spacing.lg + _subtitleHeight;
    final collapsedBottom = (_toolbar - _titleHeight * _collapsedScale) / 2;
    final titleBottom = lerpDouble(expandedBottom, collapsedBottom, t)!;
    final scale = lerpDouble(1, _collapsedScale, t)!;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(
          bottom: BorderSide(
            color: colors.separator.withValues(alpha: t >= 0.98 ? 1 : 0),
            width: 0.6,
          ),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (eyebrow != null)
            Positioned(
              left: Spacing.page,
              right: Spacing.page,
              bottom: titleBottom + _titleHeight + 2,
              child: Opacity(
                opacity: fade,
                child: Text(
                  eyebrow!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label.copyWith(color: colors.accent),
                ),
              ),
            ),
          Positioned(
            left: Spacing.page,
            right: Spacing.page + (trailing == null ? 0 : 48),
            bottom: titleBottom,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.bottomLeft,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.h1.copyWith(color: colors.textPrimary),
              ),
            ),
          ),
          if (subtitle != null)
            Positioned(
              left: Spacing.page,
              right: Spacing.page,
              bottom: Spacing.lg,
              height: _subtitleHeight,
              child: Opacity(
                opacity: fade,
                child: Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: colors.textSecondary),
                ),
              ),
            ),
          if (trailing != null)
            Positioned(
              right: Spacing.sm,
              top: topInset + (_toolbar - 48) / 2,
              child: SizedBox(width: 48, height: 48, child: trailing),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_LargeTitleHeader old) =>
      old.title != title ||
      old.eyebrow != eyebrow ||
      old.subtitle != subtitle ||
      old.trailing != trailing ||
      old.topInset != topInset ||
      old.colors != colors ||
      old.textScale != textScale;
}
