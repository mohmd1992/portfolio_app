import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/motion.dart';
import '../core/perf_governor.dart';
import '../theme/app_theme.dart';
import 'device_frame.dart';
import 'tappable.dart';

/// Bringing a screen to the front: 500ms on the standard curve.
const Duration kScreenSwap = Duration(milliseconds: 500);

enum GalleryMode {
  /// One device, as the Work rows looked before galleries (0 or 1 screens).
  single,

  /// Desktop: the front device large, the others behind it to one side.
  set,

  /// Tablet and mobile: a horizontal snap row, the next device peeking.
  strip,
}

typedef Slot = ({double x, double scale});

/// Geometry of one app's gallery for the width it gets. Plain numbers, so
/// the Work row can size its parallax box before building anything.
@immutable
class GalleryLayout {
  const GalleryLayout._(
      this.mode, this.deviceWidth, this.size, this.frontOnRight);

  factory GalleryLayout.of({
    required double maxWidth,
    required int count,
    required bool desktop,
    bool frontOnRight = false,
  }) {
    if (count <= 1) {
      final w = math.min(maxWidth, singleWidth);
      return GalleryLayout._(GalleryMode.single, w,
          Size(w, DeviceFrame.heightFor(w)), frontOnRight);
    }
    if (desktop) {
      final w = math.min(maxWidth / setSpan, setMaxWidth);
      return GalleryLayout._(
          GalleryMode.set, w, Size(w * setSpan, _withDots(w)), frontOnRight);
    }
    final w =
        math.max(0.0, math.min(maxWidth - stripGap - stripPeek, singleWidth));
    final viewport = math.min(maxWidth, w + stripGap + stripPeek);
    return GalleryLayout._(
        GalleryMode.strip, w, Size(viewport, _withDots(w)), frontOnRight);
  }

  /// The single device's width, unchanged from before galleries.
  static const double singleWidth = 280;

  /// Front device in a desktop set, at most.
  static const double setMaxWidth = 260;

  /// Front, then each device further back.
  static const List<double> setScales = [1.0, 0.86, 0.74, 0.64];

  /// Each device covers this much of the one behind it (cap: 24%).
  static const double setOverlap = 0.2;

  /// Left edge of each slot, in front-device widths.
  static final List<double> setLefts = () {
    final lefts = <double>[0];
    for (var k = 1; k < setScales.length; k++) {
      lefts.add(lefts.last + setScales[k - 1] - setOverlap * setScales[k]);
    }
    return lefts;
  }();

  /// Width of a full set (all four slots), in front-device widths.
  static final double setSpan = setLefts.last + setScales.last;

  static const double stripGap = 16;
  static const double stripPeek = 32;
  static const double dotsGap = 20;
  static const double dotsHeight = 28;

  static double _withDots(double w) =>
      DeviceFrame.heightFor(w) + dotsGap + dotsHeight;

  final GalleryMode mode;

  /// Width of the front (largest) device.
  final double deviceWidth;

  /// The whole gallery, dots included.
  final Size size;

  /// Desktop set: front device at the right, the others fanning left.
  final bool frontOnRight;

  double get deviceHeight => DeviceFrame.heightFor(deviceWidth);

  /// Left edge (in front-device widths) and scale of set slot [k].
  Slot slot(int k) {
    final s = setScales[k];
    return (
      x: frontOnRight ? setSpan - setLefts[k] - s : setLefts[k],
      scale: s
    );
  }

  /// Start and end (in front-device widths) of the first [n] slots.
  (double, double) extent(int n) {
    final end = setLefts[n - 1] + setScales[n - 1];
    return frontOnRight ? (setSpan - end, setSpan) : (0, end);
  }
}

/// One app's screenshots: a single device, a desktop set, or a snap row,
/// per [layout]. Screens are labeled "Gooolak screen 2 of 3".
class ScreenGallery extends StatefulWidget {
  const ScreenGallery({
    super.key,
    required this.name,
    required this.screens,
    required this.layout,
    required this.wipe,
  });

  final String name;

  /// Bundled screenshot numbers, in order, e.g. [1, 2, 4]. Empty shows the
  /// generated stand-in.
  final List<int> screens;

  final GalleryLayout layout;

  /// Reveal: each screen wipes up from the bottom as this runs 0 to 1.
  final Animation<double> wipe;

  @override
  State<ScreenGallery> createState() => _ScreenGalleryState();
}

class _ScreenGalleryState extends State<ScreenGallery> {
  /// Screen in each set slot; slot 0 is the front.
  List<int> _order = [];
  int _front = 0;
  List<FocusNode> _nodes = [];

  /// Screens whose images may load: the current one and the next.
  final Set<int> _loaded = {};

  PageController? _pages;
  double? _pagesFraction;

  int get _count => widget.screens.length;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(ScreenGallery old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.screens, widget.screens)) _reset();
  }

  @override
  void dispose() {
    for (final n in _nodes) {
      n.dispose();
    }
    _pages?.dispose();
    super.dispose();
  }

  void _reset() {
    for (final n in _nodes) {
      n.dispose();
    }
    _order = [for (var i = 0; i < _count; i++) i];
    _nodes = [
      for (var i = 0; i < _count; i++)
        FocusNode(debugLabel: '${widget.name} screen ${i + 1}'),
    ];
    _front = 0;
    _loaded
      ..clear()
      ..addAll([0, 1]);
    _pages?.dispose();
    _pages = null;
    _pagesFraction = null;
  }

  String _label(int i) => '${widget.name} screen ${i + 1} of $_count';

  /// Swaps screen [i] into the front slot.
  void _setFront(int i) {
    final slot = _order.indexOf(i);
    _order[slot] = _order[0];
    _order[0] = i;
    _front = i;
    _loaded
      ..add(i)
      ..add(i + 1);
  }

  void _show(int i, {bool focus = false}) {
    if (i < 0 || i >= _count) return;
    if (i != _front) {
      setState(() => _setFront(i));
      final pages = _pages;
      if (widget.layout.mode == GalleryMode.strip &&
          pages != null &&
          pages.hasClients) {
        if (reduceMotion(context)) {
          pages.jumpToPage(i);
        } else {
          pages.animateToPage(i, duration: kScreenSwap, curve: Motion.standard);
        }
      }
    }
    if (focus) _nodes[i].requestFocus();
  }

  Widget _wiped(Widget child) =>
      ClipRect(clipper: _WipeClip(widget.wipe), child: child);

  @override
  Widget build(BuildContext context) {
    return switch (widget.layout.mode) {
      GalleryMode.single => _single(),
      GalleryMode.set => _set(context),
      GalleryMode.strip => _strip(context),
    };
  }

  // -------------------------------------------------------------------------

  Widget _single() {
    return _HoverLift(
      child: RepaintBoundary(
        child: DeviceFrame(
          width: widget.layout.deviceWidth,
          semanticLabel: '${widget.name} app on a phone',
          child: _wiped(AppScreen(
            name: widget.name,
            hasImage: _count > 0,
            screen: _count > 0 ? widget.screens.first : 1,
            decodeAtLayoutSize: true,
          )),
        ),
      ),
    );
  }

  Widget _device(int i, {required bool front, required bool lift}) {
    final show = widget.layout.mode == GalleryMode.set || _loaded.contains(i);
    return FocusTraversalOrder(
      order: NumericFocusOrder(i.toDouble()),
      child: _DeviceButton(
        focusNode: _nodes[i],
        label: _label(i),
        front: front,
        lift: lift,
        onActivate: () => _show(i),
        onStep: (d) => _show(_front + d, focus: true),
        child: RepaintBoundary(
          child: DeviceFrame(
            width: widget.layout.deviceWidth,
            child: _wiped(show
                ? AppScreen(
                    name: widget.name,
                    screen: widget.screens[i],
                    decodeAtLayoutSize: true,
                  )
                : const ColoredBox(color: AppColors.paper)),
          ),
        ),
      ),
    );
  }

  Widget _dots() {
    return ExcludeFocus(
      // Devices are the keyboard path; the dots are for pointer and
      // screen readers, so Tab doesn't stop on every one twice.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _count; i++)
            _Dot(
              label: 'Show ${_label(i)}',
              active: i == _front,
              onTap: () => _show(i),
            ),
        ],
      ),
    );
  }

  Widget _set(BuildContext context) {
    final l = widget.layout;
    final w = l.deviceWidth;
    final h = l.deviceHeight;
    final swap = Motion.of(context, kScreenSwap);
    final (start, end) = l.extent(_count);

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: l.size.width,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Back to front, so the front device paints last.
                for (var s = _count - 1; s >= 0; s--)
                  TweenAnimationBuilder<Slot>(
                    key: ValueKey<int>(_order[s]),
                    tween: _SlotTween(end: l.slot(s)),
                    duration: swap,
                    curve: Motion.standard,
                    // Scaled from the top-left, then moved so every device
                    // stands on the same baseline.
                    builder: (context, g, child) => Transform(
                      transform: Matrix4.diagonal3Values(g.scale, g.scale, 1)
                        ..setTranslationRaw(g.x * w, h * (1 - g.scale), 0),
                      child: child,
                    ),
                    child: _device(_order[s], front: s == 0, lift: true),
                  ),
              ],
            ),
          ),
          const SizedBox(height: GalleryLayout.dotsGap),
          Padding(
            padding: EdgeInsets.only(left: start * w),
            child: SizedBox(
              width: (end - start) * w,
              height: GalleryLayout.dotsHeight,
              child: Center(child: _dots()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _strip(BuildContext context) {
    final l = widget.layout;
    final fraction = (l.deviceWidth + GalleryLayout.stripGap) / l.size.width;
    if (_pages == null || _pagesFraction != fraction) {
      final old = _pages;
      _pages = PageController(viewportFraction: fraction, initialPage: _front);
      _pagesFraction = fraction;
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    final pages = _pages!;
    const sideScale = 0.86;
    final lite = LiteMode.of(context);

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: l.size.width,
            height: l.deviceHeight,
            // Clipped at the right edge only, so the peek stays exactly
            // 32px while shadows still fall outside the row.
            child: ClipRect(
              clipper: lite ? const _StripClip.lite() : const _StripClip(),
              child: PageView.builder(
                controller: pages,
                clipBehavior: Clip.none,
                padEnds: false,
                allowImplicitScrolling: true,
                itemCount: _count,
                onPageChanged: (p) => setState(() => _setFront(p)),
                itemBuilder: (context, i) => Align(
                  alignment: Alignment.bottomLeft,
                  // Lite: side devices stay full size and opaque; the
                  // clip hides the ones already passed.
                  child: lite
                      ? _device(i, front: i == _front, lift: false)
                      : AnimatedBuilder(
                          animation: pages,
                          // Smaller with distance from the front, anchored
                          // bottom-left so the peek keeps its 32px.
                          builder: (context, child) {
                            final page = pages.hasClients &&
                                    pages.position.haveDimensions
                                ? pages.page ?? _front.toDouble()
                                : _front.toDouble();
                            final d = (page - i).abs().clamp(0.0, 1.0);
                            // Screens already passed fade out as they leave, so
                            // nothing shows to the left of the front device.
                            final gone = (page - i).clamp(0.0, 1.0);
                            return Opacity(
                              opacity: 1 - gone,
                              child: Transform.scale(
                                scale: 1 - (1 - sideScale) * d,
                                alignment: Alignment.bottomLeft,
                                child: child,
                              ),
                            );
                          },
                          child: _device(i, front: i == _front, lift: false),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: GalleryLayout.dotsGap),
          SizedBox(
            height: GalleryLayout.dotsHeight,
            child: Center(child: _dots()),
          ),
        ],
      ),
    );
  }
}

class _SlotTween extends Tween<Slot> {
  _SlotTween({super.end});

  @override
  Slot lerp(double t) => (
        x: begin!.x + (end!.x - begin!.x) * t,
        scale: begin!.scale + (end!.scale - begin!.scale) * t,
      );
}

class _StepIntent extends Intent {
  const _StepIntent(this.delta);

  final int delta;
}

const _arrowKeys = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
  SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
};

/// A device in a set or snap row: focusable, Enter/Space/click brings it
/// to the front, arrow keys step to the next or previous screen.
class _DeviceButton extends StatefulWidget {
  const _DeviceButton({
    required this.focusNode,
    required this.label,
    required this.front,
    required this.lift,
    required this.onActivate,
    required this.onStep,
    required this.child,
  });

  final FocusNode focusNode;
  final String label;
  final bool front;

  /// Lift 6px on mouse hover while not in front.
  final bool lift;
  final VoidCallback onActivate;
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  State<_DeviceButton> createState() => _DeviceButtonState();
}

class _DeviceButtonState extends State<_DeviceButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    Object? activate(Intent _) {
      widget.onActivate();
      return null;
    }

    return FocusableActionDetector(
      focusNode: widget.focusNode,
      mouseCursor: widget.front ? MouseCursor.defer : SystemMouseCursors.click,
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      shortcuts: _arrowKeys,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: activate),
        // On the web, Enter sends this one instead.
        ButtonActivateIntent:
            CallbackAction<ButtonActivateIntent>(onInvoke: activate),
        _StepIntent: CallbackAction<_StepIntent>(onInvoke: (intent) {
          widget.onStep(intent.delta);
          return null;
        }),
      },
      child: Semantics(
        button: true,
        selected: widget.front,
        label: widget.label,
        onTap: widget.onActivate,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onActivate,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(
                end: widget.lift && _hovered && !widget.front ? -6 : 0),
            duration: Motion.of(context, Motion.ui),
            curve: Motion.standard,
            builder: (context, dy, child) =>
                Transform.translate(offset: Offset(0, dy), child: child),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DeviceFrame.radius),
                border: Border.all(
                  color: _focused ? AppColors.rose : const Color(0x00000000),
                  width: FocusRing.width,
                ),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The single device lifts 6px while the mouse is over it, as before.
class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.child});

  final Widget child;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  void _set(PointerEvent e, bool value) {
    if (e.kind != PointerDeviceKind.mouse) return;
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (e) => _set(e, true),
      onExit: (e) => _set(e, false),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: _hovered ? -6 : 0),
        duration: Motion.of(context, Motion.ui),
        curve: Motion.standard,
        builder: (context, dy, child) =>
            Transform.translate(offset: Offset(0, dy), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Indicator dot: rose pill when current, small mute dot otherwise.
class _Dot extends StatelessWidget {
  const _Dot({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      selected: active,
      onTap: onTap,
      builder: (context, state) => Container(
        height: GalleryLayout.dotsHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.micro),
          curve: Motion.easeOut,
          width: active ? 20 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: active
                ? AppColors.rose
                : AppColors.mute.withValues(alpha: state.hovered ? 0.8 : 0.45),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// Room for shadows above, below and left (the previous device has faded
/// out); a hard edge only on the right.
class _StripClip extends CustomClipper<Rect> {
  const _StripClip() : _left = -_shadow;

  /// Also clips the left edge, just outside the gap, so screens already
  /// passed are hidden without fading them out.
  const _StripClip.lite() : _left = -GalleryLayout.stripGap;

  static const double _shadow = 64;

  final double _left;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(_left, -_shadow, size.width, size.height + _shadow);

  @override
  bool shouldReclip(_StripClip old) => old._left != _left;
}

/// Bottom-to-top wipe of a device screen.
class _WipeClip extends CustomClipper<Rect> {
  _WipeClip(this.progress) : super(reclip: progress);

  final Animation<double> progress;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
      0, size.height * (1 - progress.value), size.width, size.height);

  @override
  bool shouldReclip(_WipeClip old) => old.progress != progress;
}
