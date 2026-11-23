import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

/// One UI–style theme picker tile: a miniature phone showing the palette, the
/// option's name, and a radio dot underneath.
class ThemePreviewTile extends StatelessWidget {
  const ThemePreviewTile({
    super.key,
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemePreference mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final screen = switch (mode) {
      ThemePreference.light => const _MiniScreen(AppColors.light),
      ThemePreference.dark => const _MiniScreen(AppColors.dark),
      ThemePreference.system => const Stack(
          fit: StackFit.expand,
          children: [
            _MiniScreen(AppColors.light),
            ClipRect(clipper: _RightHalf(), child: _MiniScreen(AppColors.dark)),
          ],
        ),
    };

    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 66,
              height: 108,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: selected ? c.accent : c.separator,
                  width: selected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: screen,
              ),
            ),
            const SizedBox(height: Spacing.sm + 2),
            Text(
              label,
              style: AppText.label.copyWith(
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
            const SizedBox(height: Spacing.sm),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? c.accent : Colors.transparent,
                border: Border.all(
                  color: selected ? c.accent : c.textMuted,
                  width: 1.6,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// A tiny abstract app screen drawn with a palette.
class _MiniScreen extends StatelessWidget {
  const _MiniScreen(this.p);

  final AppColors p;

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, Color color, {double h = 4}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(h),
          ),
        );

    return ColoredBox(
      color: p.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bar(26, p.textPrimary, h: 5),
            const SizedBox(height: 6),
            Container(
              height: 30,
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 18,
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 18,
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              height: 14,
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RightHalf extends CustomClipper<Rect> {
  const _RightHalf();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height);

  @override
  bool shouldReclip(_RightHalf oldClipper) => false;
}
