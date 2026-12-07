import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'breakpoints.dart';

/// Watches how long frames take while the page scrolls and switches the
/// site to "lite" quality when this device can't keep up.
///
/// Lite: one small shadow per device, no parallax, no hero tilt, no fade
/// or scale on side devices. It is a one-way switch: once on, it stays on
/// for the session, so the page never flips between looks.
class PerfGovernor {
  PerfGovernor();

  static final PerfGovernor instance = PerfGovernor();

  /// Scrolling frames looked at together.
  static const int window = 60;

  /// Lite turns on when the window's 75th percentile frame takes longer.
  static const double budgetMs = 14;

  /// A frame counts as a scrolling frame up to this long after a scroll.
  static const Duration scrollGrace = Duration(milliseconds: 250);

  /// True once frames were too slow. Never goes back to false.
  final ValueNotifier<bool> lite = ValueNotifier(false);

  final List<double> _samples = [];
  int _next = 0;
  Duration _lastScroll = const Duration(days: -1);
  bool _listening = false;

  /// Starts listening to the engine's frame timings.
  void start() {
    if (_listening || lite.value) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void _stop() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  /// Call on every scroll offset change.
  void noteScroll([Duration? now]) => _lastScroll = now ?? _now();

  static Duration _now() =>
      Duration(microseconds: DateTime.now().microsecondsSinceEpoch);

  void _onTimings(List<FrameTiming> timings) {
    // Timings arrive in small batches; frames in a batch that lands while
    // (or just after) the page scrolls are scrolling frames.
    if (_now() - _lastScroll > scrollGrace) return;
    for (final t in timings) {
      addSample((t.buildDuration + t.rasterDuration).inMicroseconds / 1000);
      if (lite.value) return;
    }
  }

  /// Adds one scrolling frame's cost in ms. Public for tests.
  @visibleForTesting
  void addSample(double ms) {
    if (lite.value) return;
    if (_samples.length < window) {
      _samples.add(ms);
    } else {
      _samples[_next] = ms;
      _next = (_next + 1) % window;
    }
    if (_samples.length == window && p75 > budgetMs) {
      lite.value = true;
      _stop();
    }
  }

  /// 75th percentile of the current window, in ms.
  @visibleForTesting
  double get p75 {
    if (_samples.isEmpty) return 0;
    final s = [..._samples]..sort();
    return s[math.min(s.length - 1, (s.length * 0.75).floor())];
  }
}

/// Whether this subtree draws in lite quality: the governor switched it on,
/// or the screen is phone-sized.
class LiteMode extends InheritedWidget {
  const LiteMode({super.key, required this.lite, required super.child});

  final bool lite;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LiteMode>()?.lite ?? false;

  @override
  bool updateShouldNotify(LiteMode old) => old.lite != lite;
}

/// Provides [LiteMode] from [governor] and the screen width.
class LiteScope extends StatelessWidget {
  const LiteScope({super.key, required this.governor, required this.child});

  final PerfGovernor governor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return ValueListenableBuilder<bool>(
      valueListenable: governor.lite,
      builder: (context, lite, child) =>
          LiteMode(lite: lite || mobile, child: child!),
      child: child,
    );
  }
}
