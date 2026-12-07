import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

typedef TapState = ({bool hovered, bool focused});

/// Shared base for every custom control on the page:
/// keyboard focus (Tab), Enter/Space activation (on the web too), pointer
/// cursor, hover/focus state for the builder, and one semantics node with
/// a label and a tap action.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.onTap,
    required this.label,
    required this.builder,
    this.link = false,
    this.selected,
  });

  final VoidCallback onTap;

  /// Accessible name. Replaces the semantics of everything inside.
  final String label;

  /// Announce as a link instead of a button.
  final bool link;

  /// For toggles and nav items: whether this one is current.
  final bool? selected;

  final Widget Function(BuildContext context, TapState state) builder;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _hovered = false;
  bool _focused = false;

  Object? _activate(Intent _) {
    widget.onTap();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
        // Flutter web sends Enter as this one, not ActivateIntent.
        ButtonActivateIntent:
            CallbackAction<ButtonActivateIntent>(onInvoke: _activate),
      },
      child: Semantics(
        button: !widget.link,
        link: widget.link,
        selected: widget.selected,
        label: widget.label,
        onTap: widget.onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child:
              widget.builder(context, (hovered: _hovered, focused: _focused)),
        ),
      ),
    );
  }
}

/// 2px rose ring shown while [visible]. Always takes the same space,
/// so focus never shifts layout.
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    required this.visible,
    required this.radius,
    required this.child,
  });

  final bool visible;
  final double radius;
  final Widget child;

  static const double width = 2;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: visible ? AppColors.rose : const Color(0x00000000),
          width: width,
        ),
      ),
      child: child,
    );
  }
}
