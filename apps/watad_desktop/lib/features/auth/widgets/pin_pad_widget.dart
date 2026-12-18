import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';

/// 4-digit PIN entry with masked indicator boxes, physical keyboard support,
/// and a tactile 3x4 matte numeric keypad for touchscreens.
class PinCodeEntry extends StatefulWidget {
  const PinCodeEntry({
    super.key,
    required this.onSubmitPin,
    this.onChanged,
  });

  final ValueChanged<String> onSubmitPin;
  final VoidCallback? onChanged;

  @override
  State<PinCodeEntry> createState() => _PinCodeEntryState();
}

class _PinCodeEntryState extends State<PinCodeEntry> {
  final FocusNode _focusNode = FocusNode();
  String _pin = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_pin.length >= 4) return;
    widget.onChanged?.call();
    setState(() {
      _pin += digit;
    });
    if (_pin.length == 4) {
      final completed = _pin;
      setState(() => _pin = '');
      widget.onSubmitPin(completed);
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    widget.onChanged?.call();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _clear() {
    if (_pin.isEmpty) return;
    widget.onChanged?.call();
    setState(() => _pin = '');
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final ch = event.character;
    if (ch != null && RegExp(r'^[0-9]$').hasMatch(ch)) {
      _appendDigit(ch);
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _clear();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.enter && _pin.length == 4) {
      final completed = _pin;
      setState(() => _pin = '');
      widget.onSubmitPin(completed);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        onTap: () => _focusNode.requestFocus(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 4-digit masked PIN indicator slots (LTR order for digits)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    Container(
                      width: 50,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(
                          color: i == _pin.length
                              ? colors.accent
                              : (i < _pin.length
                                  ? colors.borderStrong
                                  : colors.border),
                          width: i == _pin.length ? 1.5 : 1,
                        ),
                        borderRadius: BorderRadius.circular(spacing.borderRadius),
                      ),
                      child: i < _pin.length
                          ? Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colors.textPrimary,
                                shape: BoxShape.circle,
                              ),
                            )
                          : Text(
                              '•',
                              style: TextStyle(
                                color: colors.textMuted,
                                fontSize: 16,
                              ),
                            ),
                    ),
                    if (i < 3) const SizedBox(width: 10),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            // 3x4 Tactile Matte Numeric Keypad (LTR layout for 1-9, 0)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: [
                  _buildKeyRow(['1', '2', '3'], colors, spacing),
                  const SizedBox(height: 6),
                  _buildKeyRow(['4', '5', '6'], colors, spacing),
                  const SizedBox(height: 6),
                  _buildKeyRow(['7', '8', '9'], colors, spacing),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _KeypadActionButton(
                          label: 'مسح',
                          colors: colors,
                          spacing: spacing,
                          onTap: _clear,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _KeypadDigitButton(
                          digit: '0',
                          colors: colors,
                          spacing: spacing,
                          onTap: () => _appendDigit('0'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _KeypadActionButton(
                          icon: Icons.backspace_outlined,
                          colors: colors,
                          spacing: spacing,
                          onTap: _backspace,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyRow(
    List<String> digits,
    WatadColors colors,
    WatadSpacing spacing,
  ) {
    return Row(
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          Expanded(
            child: _KeypadDigitButton(
              digit: digits[i],
              colors: colors,
              spacing: spacing,
              onTap: () => _appendDigit(digits[i]),
            ),
          ),
          if (i < digits.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _KeypadDigitButton extends StatelessWidget {
  const _KeypadDigitButton({
    required this.digit,
    required this.colors,
    required this.spacing,
    required this.onTap,
  });

  final String digit;
  final WatadColors colors;
  final WatadSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Text(
          digit,
          style: context.tabularStyle(
            Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}

class _KeypadActionButton extends StatelessWidget {
  const _KeypadActionButton({
    this.label,
    this.icon,
    required this.colors,
    required this.spacing,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final WatadColors colors;
  final WatadSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: icon != null
            ? Icon(icon, size: 17, color: colors.textSecondary)
            : Text(
                label ?? '',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
      ),
    );
  }
}
