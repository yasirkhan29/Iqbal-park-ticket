import 'package:flutter/material.dart';

import 'shared_widgets.dart';

enum GlassButtonTone {
  /// Solid primary — matches the login SIGN IN button.
  primary,

  /// Neutral outlined — cancel / secondary actions.
  secondary,

  /// Red solid — destructive confirms.
  danger,
}

/// Minimal flat action button used across the app.
class GlassButton extends StatefulWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.compact = false,
    this.tone = GlassButtonTone.primary,
    this.height,
  });

  /// Icon + label convenience constructor.
  const GlassButton.icon({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
    this.expand = false,
    this.compact = false,
    this.tone = GlassButtonTone.primary,
    this.height,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool expand;
  final bool compact;
  final GlassButtonTone tone;
  final double? height;

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  Color get _fill {
    return switch (widget.tone) {
      GlassButtonTone.primary => AppUi.accent,
      GlassButtonTone.secondary => Colors.transparent,
      GlassButtonTone.danger => AppUi.danger,
    };
  }

  Color get _hoverFill {
    return switch (widget.tone) {
      GlassButtonTone.primary => const Color(0xFF127A59),
      GlassButtonTone.secondary => AppUi.fill(context),
      GlassButtonTone.danger => const Color(0xFFC93D42),
    };
  }

  Color get _labelColor {
    return switch (widget.tone) {
      GlassButtonTone.secondary => AppUi.ink(context),
      _ => Colors.white,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bool active = _hovered && _enabled;
    final double h = widget.height ?? (widget.compact ? 40 : 48);
    final double radius = widget.compact ? 8 : 10;
    final bool isSecondary = widget.tone == GlassButtonTone.secondary;

    Widget content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      child: widget.loading
          ? SizedBox(
              key: const ValueKey<String>('loading'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(_labelColor),
              ),
            )
          : Row(
              key: ValueKey<String>('label-${widget.label}'),
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (widget.icon != null) ...<Widget>[
                  Icon(
                    widget.icon,
                    size: widget.compact ? 16 : 18,
                    color: _labelColor,
                  ),
                  SizedBox(width: widget.compact ? 6 : 8),
                ],
                if (widget.expand)
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: widget.compact ? 0.2 : 0.6,
                        fontSize: widget.compact ? 13 : 14,
                        color: _labelColor,
                      ),
                    ),
                  )
                else
                  Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      letterSpacing: widget.compact ? 0.2 : 0.6,
                      fontSize: widget.compact ? 13 : 14,
                      color: _labelColor,
                    ),
                  ),
              ],
            ),
    );

    final Widget button = MouseRegion(
      cursor: !_enabled
          ? SystemMouseCursors.basic
          : widget.loading
              ? SystemMouseCursors.progress
              : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _enabled
            ? () {
                setState(() => _pressed = false);
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 100),
          child: Opacity(
            opacity: widget.onPressed == null ? 0.45 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: h,
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 12 : 16,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                color: active ? _hoverFill : _fill,
                border: Border.all(
                  color: isSecondary
                      ? AppUi.border(context)
                      : (active ? _hoverFill : _fill),
                ),
              ),
              child: content,
            ),
          ),
        ),
      ),
    );

    if (widget.expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
