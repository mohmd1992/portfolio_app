import 'package:flutter/widgets.dart';

/// Durations and curves from DESIGN.md.
abstract final class Motion {
  static const Duration micro = Duration(milliseconds: 160);
  static const Duration ui = Duration(milliseconds: 280);
  static const Duration scroll = Duration(milliseconds: 700);
  static const Duration reveal = Duration(milliseconds: 800);
  static const Duration revealLong = Duration(milliseconds: 900);

  static const Curve standard = Cubic(0.2, 0.8, 0.2, 1);
  static const Curve easeOut = Curves.easeOutCubic;

  /// [d], or zero when the platform asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      reduceMotion(context) ? Duration.zero : d;
}

/// True when non-essential motion should be skipped.
bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);
