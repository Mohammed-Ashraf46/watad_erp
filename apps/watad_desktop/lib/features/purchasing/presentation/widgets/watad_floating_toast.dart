import 'dart:async';

import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

enum WatadToastTone { info, success, warning, error }

/// Non-obstructive top-center floating toast controller using [OverlayEntry]
/// so bottom financial summary bars are never covered by SnackBars.
class WatadFloatingToastController {
  static final WatadFloatingToastController _shared =
      WatadFloatingToastController();

  static void showTransient(
    BuildContext context, {
    required String message,
    WatadToastTone tone = WatadToastTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 3500),
  }) {
    _shared.show(
      context,
      message: message,
      tone: tone,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    );
  }

  OverlayEntry? _entry;
  Timer? _timer;

  void dismiss() {
    _timer?.cancel();
    _timer = null;
    if (_entry?.mounted ?? false) {
      _entry?.remove();
    }
    _entry = null;
  }

  void show(
    BuildContext context, {
    required String message,
    WatadToastTone tone = WatadToastTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 3500),
  }) {
    dismiss();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _entry = OverlayEntry(
      builder: (ctx) {
        final colors = ctx.watadColors;
        final spacing = ctx.watadSpacing;
        final textTheme = Theme.of(ctx).textTheme;

        final palette = switch (tone) {
          WatadToastTone.success => colors.emerald,
          WatadToastTone.warning => colors.amber,
          WatadToastTone.error => colors.rose,
          WatadToastTone.info => colors.blue,
        };
        final icon = switch (tone) {
          WatadToastTone.success => Icons.check_circle_outline,
          WatadToastTone.warning => Icons.warning_amber_rounded,
          WatadToastTone.error => Icons.error_outline,
          WatadToastTone.info => Icons.info_outline,
        };

        return Positioned(
          top: 10,
          left: 16,
          right: 16,
          child: IgnorePointer(
            ignoring: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  color: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(
                          color: palette.tintBorder,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(
                          spacing.borderRadius,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: palette.tintBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Icon(icon, size: 15, color: palette.primary),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (actionLabel != null && onAction != null) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () {
                                dismiss();
                                onAction();
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                foregroundColor: palette.primary,
                              ),
                              child: Text(
                                actionLabel,
                                style: textTheme.labelSmall?.copyWith(
                                  color: palette.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: dismiss,
                            icon: Icon(
                              Icons.close,
                              size: 14,
                              color: colors.textMuted,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 22,
                              minHeight: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlay.insert(_entry!);
    _timer = Timer(duration, dismiss);
  }
}
