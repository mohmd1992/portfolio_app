import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/perf_governor.dart';
import '../data/project_visuals.dart';
import '../theme/app_theme.dart';

/// Fraction of a screenshot's height cropped from its top at render time,
/// to hide a status bar captured in the image. The files stay untouched.
/// 0 shows the whole image.
const double kStatusBarCrop = 0;

/// Pixel height to decode a screenshot at, for a screen [screenHeight]
/// logical pixels tall at [dpr].
int screenDecodeHeight(double screenHeight, double dpr) =>
    math.max(1, (screenHeight / (1 - kStatusBarCrop) * dpr).ceil());

/// The image a screenshot is drawn from. [AppScreen] and the precache both
/// build it here, so they share one image cache entry.
ImageProvider screenshotImage(String name, int screen, {int? cacheHeight}) =>
    ResizeImage.resizeIfNeeded(
        null, cacheHeight, AssetImage(screenshotPath(name, screen)));

/// Phone body: basalt bezel, radius 44, island pill, two soft shadow layers.
class DeviceFrame extends StatelessWidget {
  const DeviceFrame({
    super.key,
    required this.width,
    required this.child,
    this.semanticLabel,
  });

  static const double aspect = 9 / 19.5;
  static const double radius = 44;
  static const double bezel = 10;

  final double width;
  final Widget child;

  /// Read as one image by screen readers, e.g. "DeliverIt app on a phone".
  final String? semanticLabel;

  static double heightFor(double width) => width / aspect;

  /// Height of the screen inside the bezel.
  static double screenHeightFor(double width) => heightFor(width) - 2 * bezel;

  @override
  Widget build(BuildContext context) {
    final frame = SizedBox(
      width: width,
      height: heightFor(width),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.basalt,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: LiteMode.of(context)
              ? const [_liteShadow]
              : [
                  BoxShadow(
                    color: AppColors.basalt.withValues(alpha: 0.16),
                    blurRadius: 40,
                    spreadRadius: -6,
                    offset: const Offset(0, 24),
                  ),
                  BoxShadow(
                    color: AppColors.basalt.withValues(alpha: 0.14),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(bezel),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius - bezel),
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: width * 0.03),
                    child: Container(
                      width: width * 0.3,
                      height: width * 0.085,
                      decoration: BoxDecoration(
                        color: AppColors.basalt,
                        borderRadius: BorderRadius.circular(width),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (semanticLabel == null) return frame;
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: frame,
    );
  }
}

/// Lite quality: one small shadow instead of two soft layers.
const _liteShadow = BoxShadow(
  color: Color(0x2910221F), // basalt at 16%
  blurRadius: 12,
  offset: Offset(0, 8),
);

/// One of the app's screenshots, or a generated stand-in when there is none.
class AppScreen extends StatelessWidget {
  const AppScreen({
    super.key,
    required this.name,
    this.hasImage = true,
    this.screen = 1,
    this.decodeAtLayoutSize = false,
  });

  final String name;

  /// False skips the asset request entirely (no 404 when we know it's absent).
  final bool hasImage;

  /// Which screenshot: assets/projects/<slug>/<screen>.png.
  final int screen;

  /// Decode the image at the size it's drawn (cacheHeight), not at full
  /// resolution, to keep memory low.
  final bool decodeAtLayoutSize;

  @override
  Widget build(BuildContext context) {
    final fallback = GeneratedScreen(name: name);
    if (!hasImage) return fallback;

    Widget image(int? cacheHeight) {
      const crop = kStatusBarCrop > 0;
      final img = Image(
        image: screenshotImage(name, screen, cacheHeight: cacheHeight),
        fit: crop ? null : BoxFit.cover,
        alignment: Alignment.topCenter,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => fallback,
      );
      if (!crop) return img;
      // Cut the top kStatusBarCrop of the image, then cover the screen.
      return FittedBox(
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        clipBehavior: Clip.hardEdge,
        child: ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1 - kStatusBarCrop,
            child: img,
          ),
        ),
      );
    }

    return Semantics(
      image: true,
      label: '$name app screen',
      child: !decodeAtLayoutSize
          ? image(null)
          : LayoutBuilder(builder: (context, c) {
              // Phone screenshots are taller than wide, so cover fills the
              // screen's height: decode to that, before the crop.
              final dpr = MediaQuery.devicePixelRatioOf(context);
              return image(c.maxHeight.isFinite
                  ? screenDecodeHeight(c.maxHeight, dpr)
                  : null);
            }),
    );
  }
}

/// Abstract app screen: accent gradient, monogram, a few UI bars.
class GeneratedScreen extends StatelessWidget {
  const GeneratedScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final accent = visualFor(name).accent;
    Color ink(double a) => AppColors.paper.withValues(alpha: a);

    return Semantics(
      image: true,
      label: '$name app screen',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [accent, Color.lerp(accent, AppColors.basalt, 0.45)!],
            ),
          ),
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            final r = w * 0.04;
            Widget bar(double widthFactor, double alpha) =>
                FractionallySizedBox(
                  widthFactor: widthFactor,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: w * 0.03,
                    decoration: BoxDecoration(
                      color: ink(alpha),
                      borderRadius: BorderRadius.circular(w),
                    ),
                  ),
                );
            Widget block(double height, double alpha, [Widget? child]) =>
                Container(
                  height: height,
                  padding: EdgeInsets.all(w * 0.05),
                  decoration: BoxDecoration(
                    color: ink(alpha),
                    borderRadius: BorderRadius.circular(r),
                  ),
                  child: child,
                );

            return Padding(
              padding:
                  EdgeInsets.fromLTRB(w * 0.08, w * 0.2, w * 0.08, w * 0.06),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: w * 0.18,
                        height: w * 0.18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ink(0.18),
                          borderRadius: BorderRadius.circular(r),
                          border: Border.all(color: ink(0.35)),
                        ),
                        child: Text(
                          monogram(name),
                          style: AppType.display(w * 0.075)
                              .copyWith(color: AppColors.paper),
                        ),
                      ),
                      SizedBox(width: w * 0.05),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.display(w * 0.075,
                                  weight: FontWeight.w700)
                              .copyWith(color: AppColors.paper),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: w * 0.08),
                  bar(0.62, 0.55),
                  SizedBox(height: w * 0.035),
                  bar(0.4, 0.3),
                  SizedBox(height: w * 0.08),
                  block(
                    w * 0.42,
                    0.14,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        bar(0.7, 0.6),
                        SizedBox(height: w * 0.03),
                        bar(0.45, 0.35),
                      ],
                    ),
                  ),
                  SizedBox(height: w * 0.04),
                  Row(
                    children: [
                      Expanded(child: block(w * 0.28, 0.1)),
                      SizedBox(width: w * 0.04),
                      Expanded(child: block(w * 0.28, 0.1)),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    height: w * 0.15,
                    decoration: BoxDecoration(
                      color: ink(0.12),
                      borderRadius: BorderRadius.circular(w),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < 4; i++)
                          Container(
                            width: w * 0.045,
                            height: w * 0.045,
                            decoration: BoxDecoration(
                              color: ink(i == 0 ? 0.85 : 0.35),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}
