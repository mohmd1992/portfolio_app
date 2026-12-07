import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/motion.dart';
import '../core/perf_governor.dart';
import '../data/project_visuals.dart';
import '../models/project.dart';
import '../theme/app_theme.dart';
import 'asset_index.dart';
import 'device_frame.dart';
import 'screenshot_precache.dart';
import 'tappable.dart';

/// One phone that cycles through the apps, tilts toward the pointer,
/// and has tappable indicators below it.
class PhoneStage extends StatefulWidget {
  const PhoneStage({
    super.key,
    required this.apps,
    required this.width,
    this.playing = true,
  });

  final List<Project> apps;
  final double width;

  /// Auto-cycling runs only while this is true (after the hero load sequence).
  final bool playing;

  @override
  State<PhoneStage> createState() => _PhoneStageState();
}

class _PhoneStageState extends State<PhoneStage> {
  static const _interval = Duration(milliseconds: 4200);
  static const _crossfade = Duration(milliseconds: 600);
  static const _maxTilt = 6 * math.pi / 180;

  int _index = 0;
  Timer? _timer;
  Set<String>? _assets;
  Offset _tilt = Offset.zero;
  bool _hovering = false;

  // Cycling pauses while the phone is scrolled out of view.
  ScrollableState? _scrollable;
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    bundledAssets().then((a) {
      if (mounted) setState(() => _assets = a);
    });
    _precache();
  }

  /// The hero draws screenshots at full size; decode them ahead.
  void _precache() {
    for (final app in widget.apps) {
      ScreenshotPrecache.instance.request(app.name, 1, null);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != _scrollable) {
      _scrollable?.position.removeListener(_checkOnScreen);
      _scrollable = scrollable;
      _scrollable?.position.addListener(_checkOnScreen);
    }
    _restartTimer();
  }

  void _checkOnScreen() {
    final box = context.findRenderObject();
    final viewport = _scrollable?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox) return;
    if (!box.attached || !box.hasSize || !viewport.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final onScreen = top < viewport.size.height && top + box.size.height > 0;
    if (onScreen != _onScreen) {
      _onScreen = onScreen;
      _restartTimer();
    }
  }

  @override
  void didUpdateWidget(PhoneStage old) {
    super.didUpdateWidget(old);
    if (_index >= widget.apps.length) _index = 0;
    _precache();
    if (old.playing != widget.playing) _restartTimer();
  }

  @override
  void dispose() {
    _scrollable?.position.removeListener(_checkOnScreen);
    _timer?.cancel();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.playing ||
        !_onScreen ||
        reduceMotion(context) ||
        widget.apps.length < 2) {
      return;
    }
    _timer = Timer.periodic(_interval, (_) {
      setState(() => _index = (_index + 1) % widget.apps.length);
    });
  }

  void _select(int i) {
    setState(() => _index = i);
    _restartTimer();
  }

  void _onHover(PointerHoverEvent e) {
    if (e.kind != PointerDeviceKind.mouse ||
        reduceMotion(context) ||
        LiteMode.of(context)) {
      return;
    }
    final w = widget.width;
    final h = DeviceFrame.heightFor(w);
    setState(() {
      _hovering = true;
      _tilt = Offset(
        (e.localPosition.dx / w * 2 - 1).clamp(-1.0, 1.0),
        (e.localPosition.dy / h * 2 - 1).clamp(-1.0, 1.0),
      );
    });
  }

  void _onExit(PointerExitEvent e) {
    if (!_hovering) return;
    setState(() {
      _hovering = false;
      _tilt = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.apps.isEmpty) return const SizedBox.shrink();
    final instant = reduceMotion(context);
    final app = widget.apps[_index];
    final current = ValueKey<int>(_index);

    final screen = AnimatedSwitcher(
      duration: instant ? Duration.zero : _crossfade,
      layoutBuilder: (cur, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (cur != null) cur],
      ),
      // Incoming screen fades and settles from 1.03 over the outgoing one,
      // which stays opaque underneath until it is removed.
      transitionBuilder: (child, anim) {
        if (child.key != current) return child;
        return FadeTransition(
          opacity: anim.drive(CurveTween(curve: Motion.easeOut)),
          child: ScaleTransition(
            scale: anim
                .drive(CurveTween(curve: Motion.standard))
                .drive(Tween<double>(begin: 1.03, end: 1.0)),
            child: child,
          ),
        );
      },
      child: AppScreen(
        key: current,
        name: app.name,
        hasImage: _assets?.contains(screenshotPath(app.name)) ?? false,
      ),
    );

    final phone = MouseRegion(
      onHover: _onHover,
      onExit: _onExit,
      child: TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(end: LiteMode.of(context) ? Offset.zero : _tilt),
        duration: _hovering ? Motion.micro : Motion.ui,
        curve: Motion.easeOut,
        builder: (context, t, child) => Transform(
          alignment: Alignment.center,
          // At rest the matrix is plain identity, so the phone is painted
          // without a perspective layer (costly while scrolling).
          transform: t == Offset.zero
              ? Matrix4.identity()
              : (Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateX(t.dy * _maxTilt)
                ..rotateY(-t.dx * _maxTilt)),
          child: child,
        ),
        child: RepaintBoundary(
          child: DeviceFrame(
            width: widget.width,
            semanticLabel: '${app.name} app on a phone',
            child: screen,
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        phone,
        const SizedBox(height: 28),
        // The old name is removed at once and only the new one fades in,
        // so two names never show together.
        AnimatedSwitcher(
          duration: instant ? Duration.zero : Motion.micro,
          layoutBuilder: (current, previous) =>
              current ?? const SizedBox.shrink(),
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: Text(
            app.name,
            key: ValueKey<String>(app.name),
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: AppColors.mute),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.apps.length; i++)
              _Indicator(
                label: 'Show ${widget.apps[i].name}',
                active: i == _index,
                onTap: () => _select(i),
              ),
          ],
        ),
      ],
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: label,
      selected: active,
      onTap: onTap,
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: 14,
        child: Container(
          height: 28,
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
                  : AppColors.mute.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}
