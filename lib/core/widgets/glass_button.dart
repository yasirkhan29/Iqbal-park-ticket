import 'dart:ui';

import 'package:flutter/material.dart';

import 'shared_widgets.dart';

enum GlassButtonTone {
  /// Green frosted primary — matches the login SIGN IN button.
  primary,

  /// Neutral white glass — cancel / secondary actions.
  secondary,

  /// Red frosted — destructive confirms.
  danger,
}

/// Liquid-glass action button used across the app.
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

  Color get _accent {
    return switch (widget.tone) {
      GlassButtonTone.primary => const Color(0xFF2ED47A),
      GlassButtonTone.secondary => Colors.white,
      GlassButtonTone.danger => const Color(0xFFFF6B6B),
    };
  }

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  Widget build(BuildContext context) {
    final Color accent = _accent;
    final bool active = _hovered && _enabled;
    final double h = widget.height ?? (widget.compact ? 40 : 48);
    final double radius = widget.compact ? 12 : 16;

    Widget content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: widget.loading
          ? SizedBox(
              key: const ValueKey<String>('loading'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation<Color>(
                  widget.tone == GlassButtonTone.secondary
                      ? Colors.white
                      : Colors.white,
                ),
              ),
            )
          : Row(
              key: ValueKey<String>('label-${widget.label}'),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (widget.icon != null) ...<Widget>[
                  Icon(widget.icon,
                      size: widget.compact ? 16 : 18, color: Colors.white),
                  SizedBox(width: widget.compact ? 6 : 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: widget.compact ? 0.4 : 1.1,
                      fontSize: widget.compact ? 13 : 14,
                      color: Colors.white,
                    ),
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
          duration: const Duration(milliseconds: 120),
          child: Opacity(
            opacity: widget.onPressed == null ? 0.45 : 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: h,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 12 : 16,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: alpha(accent, active ? 0.78 : 0.50),
                      width: 1.4,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        alpha(accent, active ? 0.60 : 0.42),
                        alpha(Colors.white, 0.20),
                        alpha(accent, active ? 0.40 : 0.26),
                      ],
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: alpha(accent, active ? 0.36 : 0.18),
                        blurRadius: active ? 24 : 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Positioned(
                        top: 0,
                        left: 12,
                        right: 12,
                        height: 14,
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  alpha(Colors.white, 0.38),
                                  alpha(Colors.white, 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      content,
                    ],
                  ),
                ),
              ),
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
