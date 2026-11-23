import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pill_button.dart';

/// Two-button confirmation (replaces `Alert.alert(title, body, [cancel, action])`).
/// Resolves to true only when the user taps the confirm button.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = false,
}) async {
  final result = await _showBottomDialog<bool>(
    context,
    (ctx) => _DialogCard(
      title: title,
      message: message,
      actions: [
        Expanded(
          child: PillButton(
            label: cancelLabel,
            variant: PillVariant.secondary,
            height: 50,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PillButton(
            label: confirmLabel,
            variant: destructive ? PillVariant.danger : PillVariant.primary,
            height: 50,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Single-button notice (replaces `Alert.alert(title, body)`).
Future<void> showMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String okLabel,
}) =>
    _showBottomDialog<void>(
      context,
      (ctx) => _DialogCard(
        title: title,
        message: message,
        actions: [
          Expanded(
            child: PillButton(
              label: okLabel,
              height: 50,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
        ],
      ),
    );

/// One UI–style dialog: a floating card anchored near the bottom of the screen
/// (within thumb reach) that slides up and fades in.
Future<T?> _showBottomDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );

class _DialogCard extends StatelessWidget {
  const _DialogCard({
    required this.title,
    required this.message,
    required this.actions,
  });

  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Material(
              color: c.card,
              borderRadius: BorderRadius.circular(Radii.xl),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: AppText.h2.copyWith(color: c.textPrimary)),
                    const SizedBox(height: Spacing.sm),
                    Text(
                      message,
                      style: AppText.body.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: Spacing.xl),
                    Row(children: actions),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
