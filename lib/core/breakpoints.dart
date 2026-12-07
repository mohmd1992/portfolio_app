import 'package:flutter/widgets.dart';

/// Breakpoints from DESIGN.md: 640 and 1024.
abstract final class Breakpoints {
  static const double tablet = 640;
  static const double desktop = 1024;
  static const double contentMax = 1180;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < tablet;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= tablet && w < desktop;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;

  /// 24 on mobile, 48 from tablet up.
  static double sidePadding(BuildContext context) =>
      isMobile(context) ? 24 : 48;
}

/// Centers [child] at no more than 1180 wide, with the side padding outside it.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.contentMax,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: Breakpoints.sidePadding(context)),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}
