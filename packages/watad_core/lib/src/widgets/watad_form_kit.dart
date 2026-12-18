import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/watad_theme_extensions.dart';

/// External label + helper/error wrapper that never uses Material floating labels.
class WatadLabeledField extends StatelessWidget {
  const WatadLabeledField({
    super.key,
    required this.label,
    required this.child,
    this.isRequired = false,
    this.errorText,
    this.helperText,
  });

  final String label;
  final Widget child;
  final bool isRequired;
  final String? errorText;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
            if (isRequired) ...[
              const SizedBox(width: 3),
              Text(
                '*',
                style: textTheme.labelMedium?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: colors.rose.primary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        child,
        if (errorText != null && errorText!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            errorText!,
            style: textTheme.labelSmall?.copyWith(
              color: colors.rose.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ] else if (helperText != null && helperText!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            helperText!,
            style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
          ),
        ],
      ],
    );
  }
}

/// Enterprise solid matte text field with external label above the input box.
class WatadTextField extends StatelessWidget {
  const WatadTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hintText,
    this.isRequired = false,
    this.errorText,
    this.helperText,
    this.obscureText = false,
    this.readOnly = false,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.textStyle,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hintText;
  final bool isRequired;
  final String? errorText;
  final String? helperText;
  final bool obscureText;
  final bool readOnly;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final TextStyle? textStyle;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final hasError = errorText != null && errorText!.isNotEmpty;
    final height = maxLines == 1 ? spacing.controlHeight + 4 : null;

    final effectiveStyle = (textStyle ?? textTheme.bodySmall)?.copyWith(
      color: readOnly ? colors.textSecondary : colors.textPrimary,
      height: 1.35,
    );

    final borderColor = hasError ? colors.rose.primary : colors.border;
    final focusedColor = hasError ? colors.rose.primary : colors.accent;

    final field = SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscureText,
        readOnly: readOnly,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        maxLines: maxLines,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textAlignVertical:
            maxLines == 1 ? TextAlignVertical.center : TextAlignVertical.top,
        style: effectiveStyle,
        decoration: InputDecoration(
          hintText: hintText,
          filled: true,
          fillColor: readOnly ? colors.panel : colors.surface,
          isDense: false,
          prefixIcon: prefixIcon,
          suffixIcon: suffixIcon,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          hintStyle: textTheme.bodySmall?.copyWith(
            color: colors.textMuted,
            height: 1.35,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            borderSide: BorderSide(color: borderColor, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            borderSide: BorderSide(color: borderColor, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            borderSide: BorderSide(color: focusedColor, width: 1.5),
          ),
        ),
      ),
    );

    if (label == null) return field;

    return WatadLabeledField(
      label: label!,
      isRequired: isRequired,
      errorText: errorText,
      helperText: helperText,
      child: field,
    );
  }
}

/// Enterprise solid matte dropdown with external label above the box.
class WatadDropdownField<T> extends StatelessWidget {
  const WatadDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.isRequired = false,
    this.errorText,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final bool isRequired;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final hasError = errorText != null && errorText!.isNotEmpty;

    return WatadLabeledField(
      label: label,
      isRequired: isRequired,
      errorText: errorText,
      child: Container(
        height: spacing.controlHeight + 4,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(
            color: hasError ? colors.rose.primary : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            items: items,
            onChanged: onChanged,
            isExpanded: true,
            dropdownColor: colors.panel,
            elevation: 0,
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            icon: Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: colors.textSecondary,
            ),
            style: textTheme.bodySmall?.copyWith(
              color: colors.textPrimary,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact toggle row placing the control directly alongside its Arabic label.
class WatadToggleRow extends StatelessWidget {
  const WatadToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.useSwitch = false,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  final bool useSwitch;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: value ? colors.accentSubtle : colors.surface,
          border: Border.all(
            color: value ? colors.accent.withAlpha(90) : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          children: [
            if (useSwitch)
              Transform.scale(
                scale: 0.8,
                child: Switch(
                  value: value,
                  onChanged: onChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              )
            else
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: value,
                  onChanged: (v) => onChanged(v ?? false),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight form section header with a subtle `1px` bottom divider.
class WatadFormSection extends StatelessWidget {
  const WatadFormSection({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
        const SizedBox(height: 6),
        Divider(height: 1, thickness: 1, color: colors.border),
      ],
    );
  }
}
