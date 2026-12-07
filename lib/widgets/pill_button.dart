import 'package:flutter/material.dart';

import '../core/motion.dart';
import '../theme/app_theme.dart';
import 'tappable.dart';

enum PillVariant { filled, outlined }

/// Pill button: filled basalt or outlined, with a 2px rose ring on keyboard focus.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillVariant.filled,
    this.link = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onPressed;
  final PillVariant variant;

  /// Announce as a link (e.g. mailto) instead of a button.
  final bool link;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final filled = variant == PillVariant.filled;
    final foreground = filled ? AppColors.limestone : AppColors.basalt;
    final pill = BorderRadius.circular(999);

    return Tappable(
      label: semanticLabel ?? label,
      link: link,
      onTap: onPressed,
      builder: (context, state) {
        final background = filled
            ? (state.hovered
                ? Color.lerp(AppColors.basalt, AppColors.wadi, 0.3)!
                : AppColors.basalt)
            : AppColors.basalt.withValues(alpha: state.hovered ? 0.06 : 0);
        return FocusRing(
          visible: state.focused,
          radius: 999,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.micro),
              curve: Motion.easeOut,
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 26),
              decoration: BoxDecoration(
                color: background,
                borderRadius: pill,
                border: filled
                    ? null
                    : Border.all(color: AppColors.basalt, width: 1.5),
              ),
              // Shrink-wrap the width, center vertically in the 52px pill.
              child: Align(
                widthFactor: 1,
                child: Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: foreground),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
