import 'package:flutter/material.dart';
import 'tokens.dart';

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.label,
    this.hintText,
    this.onChanged,
    this.keyboardType,
    this.enabled = true,
    this.maxLength,
    this.icon,
    this.prefix,
    this.isPassword = false,
    this.autofillHints,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String? label;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final bool enabled;
  final int? maxLength;

  /// Picture at the start of the field.
  final IconData? icon;

  /// Fixed text after [icon] that is part of what is typed, such as +251.
  final String? prefix;

  /// Hides what is typed, with an eye button that shows it.
  final bool isPassword;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) {
    final isPassword = widget.isPassword;
    return TextField(
      controller: widget.controller,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      enabled: widget.enabled,
      maxLength: widget.maxLength,
      obscureText: isPassword && _isHidden,
      enableSuggestions: !isPassword,
      autocorrect: !isPassword,
      style: AppTypography.typeBody,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText,
        prefixIcon: switch ((widget.icon, widget.prefix)) {
          (null, null) => null,
          (final icon, final prefix) => Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.spaceMd,
                right: AppSpacing.spaceSm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    Icon(icon, color: AppColors.colorTextSecondary),
                  if (prefix != null) ...[
                    const SizedBox(width: AppSpacing.spaceSm),
                    Text(prefix, style: AppTypography.typeBody),
                  ],
                ],
              ),
            ),
        },
        suffixIcon: isPassword
            ? IconButton(
                tooltip: _isHidden ? 'Show password' : 'Hide password',
                icon: Icon(
                  _isHidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AppColors.colorTextSecondary,
                ),
                onPressed: () => setState(() => _isHidden = !_isHidden),
              )
            : null,
        filled: true,
        fillColor: AppColors.colorSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceMd,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.radiusMd),
          borderSide: const BorderSide(color: AppColors.colorBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.radiusMd),
          borderSide: const BorderSide(color: AppColors.colorBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.radiusMd),
          borderSide: const BorderSide(
            color: AppColors.colorSecondary,
            width: AppStroke.strokeSelected,
          ),
        ),
      ),
    );
  }
}
