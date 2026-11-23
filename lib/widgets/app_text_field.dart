import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Borderless filled field; an accent outline appears only while focused.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.hint,
    this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.fontSize = 15,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: Spacing.lg,
      vertical: 15,
    ),
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.inputFormatters,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String? hint;

  /// Optional leading icon.
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final double fontSize;
  final EdgeInsetsGeometry contentPadding;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: side,
        );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      keyboardType: keyboardType,
      obscureText: obscureText,
      autocorrect: !obscureText,
      enableSuggestions: !obscureText,
      textCapitalization: TextCapitalization.none,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      // Tapping elsewhere drops focus, which is what commits the Settings
      // drafts (the RN `onBlur`) and dismisses the keyboard.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      style: AppText.bodyMedium.copyWith(
        color: c.textPrimary,
        fontSize: fontSize,
      ),
      cursorColor: c.accent,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: c.fill,
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: c.textMuted, fontSize: fontSize),
        contentPadding: contentPadding,
        prefixIcon: icon == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: Icon(icon, size: 19, color: c.textSecondary),
              ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        border: border(),
        enabledBorder: border(),
        disabledBorder: border(),
        focusedBorder: border(BorderSide(color: c.accent, width: 1.4)),
      ),
    );
  }
}
