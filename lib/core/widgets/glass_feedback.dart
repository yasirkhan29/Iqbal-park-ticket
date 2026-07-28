import 'dart:async';

import 'package:flutter/material.dart';

import 'glass_button.dart';
import 'shared_widgets.dart';

OverlayEntry? _activeGlassSnack;
Timer? _activeGlassSnackTimer;

void _dismissGlassSnack() {
  _activeGlassSnackTimer?.cancel();
  _activeGlassSnackTimer = null;
  final OverlayEntry? entry = _activeGlassSnack;
  _activeGlassSnack = null;
  if (entry == null) return;
  try {
    entry.remove();
  } catch (_) {}
}

/// Floating liquid-glass snackbar shown at the **top** of the screen.
void showGlassSnackBar(
  BuildContext context,
  String message, {
  bool error = false,
  Duration duration = const Duration(seconds: 3),
}) {
  final Color accent =
      error ? const Color(0xFFFF6B6B) : const Color(0xFF2ED47A);
  final IconData icon =
      error ? Icons.error_outline : Icons.check_circle_outline;

  final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  _dismissGlassSnack();

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext ctx) {
      return Positioned(
        top: 0,
        left: 16,
        right: 16,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: Colors.transparent,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    builder: (BuildContext context, double t, Widget? child) {
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, (1 - t) * -12),
                          child: child,
                        ),
                      );
                    },
                    child: GlassPane(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: alpha(accent, 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, color: accent, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              message,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: _dismissGlassSnack,
                            icon: Icon(
                              Icons.close,
                              size: 18,
                              color: alpha(Colors.white, 0.75),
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
        ),
      );
    },
  );

  _activeGlassSnack = entry;
  overlay.insert(entry);
  _activeGlassSnackTimer = Timer(duration, _dismissGlassSnack);
}

/// Liquid-glass confirm / alert dialog.
Future<bool?> showGlassConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String cancelLabel = 'Cancel',
  String confirmLabel = 'Confirm',
  bool destructive = false,
  IconData icon = Icons.help_outline,
}) {
  final Color accent =
      destructive ? const Color(0xFFFF6B6B) : const Color(0xFF2ED47A);

  return showDialog<bool>(
    context: context,
    barrierColor: alpha(Colors.black, 0.45),
    builder: (BuildContext ctx) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: GlassPane(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: alpha(accent, 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: alpha(Colors.white, 0.82),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GlassButton(
                        label: cancelLabel,
                        tone: GlassButtonTone.secondary,
                        expand: true,
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton(
                        label: confirmLabel,
                        tone: destructive
                            ? GlassButtonTone.danger
                            : GlassButtonTone.primary,
                        expand: true,
                        onPressed: () => Navigator.of(ctx).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Generic liquid-glass dialog shell for custom content.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext dialogContext) builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: alpha(Colors.black, 0.45),
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: builder(dialogContext),
      );
    },
  );
}

/// Multi-action liquid-glass dialog (e.g. logout / checkout choice).
Future<T?> showGlassActionDialog<T>({
  required BuildContext context,
  required String title,
  required String message,
  required List<GlassDialogAction<T>> actions,
  IconData icon = Icons.info_outline,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: alpha(Colors.black, 0.45),
    builder: (BuildContext ctx) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: GlassPane(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: alpha(const Color(0xFF2ED47A), 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: const Color(0xFF2ED47A)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: alpha(Colors.white, 0.82),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: actions.map((GlassDialogAction<T> action) {
                    return GlassButton(
                      label: action.label,
                      icon: action.icon,
                      tone: action.isPrimary
                          ? GlassButtonTone.primary
                          : GlassButtonTone.secondary,
                      compact: true,
                      onPressed: () => Navigator.of(ctx).pop(action.value),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class GlassDialogAction<T> {
  const GlassDialogAction({
    required this.label,
    required this.value,
    this.isPrimary = false,
    this.icon,
  });

  final String label;
  final T value;
  final bool isPrimary;
  final IconData? icon;
}
