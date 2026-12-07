import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data/project_visuals.dart';
import 'asset_index.dart';
import 'device_frame.dart';

/// Decodes every screenshot the page shows before it scrolls into view,
/// so no frame waits for a decode.
///
/// Widgets [request] the exact image they draw (same name, screen and
/// decode height, via [screenshotImage]), so the precached entry is the one
/// they hit. Work starts after the first frame and loads one image at a
/// time with a frame's gap between them, so it never blocks.
class ScreenshotPrecache {
  ScreenshotPrecache._();

  static final ScreenshotPrecache instance = ScreenshotPrecache._();

  final List<_Request> _queue = [];
  final Set<_Request> _seen = {};
  BuildContext? _context;
  bool _running = false;

  /// Queues screenshot [screen] of [name] at [cacheHeight] (null: full size).
  void request(String name, int screen, int? cacheHeight) {
    final r = (name: name, screen: screen, cacheHeight: cacheHeight);
    if (!_seen.add(r)) return;
    _queue.add(r);
    _pump();
  }

  /// Every screenshot requested so far, as (asset path, decode height).
  @visibleForTesting
  Set<(String, int?)> get requested => {
        for (final r in _seen) (screenshotPath(r.name, r.screen), r.cacheHeight)
      };

  /// Starts precaching with [context] (it must stay mounted).
  void start(BuildContext context) {
    _context = context;
    _pump();
  }

  /// Decoded size of everything requested so far, in bytes (estimated from
  /// the screenshots' 9:20 shape).
  int get plannedBytes => _seen.fold(0, (sum, r) {
        final h = r.cacheHeight ?? _fullHeight;
        return sum + (h * h * _shape).round() * 4;
      });

  static const int _fullHeight = 1600;
  static const double _shape = 720 / 1600;

  Future<void> _pump() async {
    if (_running || _context == null) return;
    _running = true;
    final assets = await bundledAssets();
    while (_queue.isNotEmpty) {
      final context = _context;
      if (context == null || !context.mounted) break;
      // Keep every planned image resident, with room for the rest.
      final cache = PaintingBinding.instance.imageCache;
      cache.maximumSizeBytes =
          math.max(cache.maximumSizeBytes, plannedBytes + (48 << 20));
      final r = _queue.removeAt(0);
      if (!assets.contains(screenshotPath(r.name, r.screen))) continue;
      await precacheImage(
        screenshotImage(r.name, r.screen, cacheHeight: r.cacheHeight),
        context,
        onError: (_, __) {},
      );
      // A frame's gap, so decodes never pile into one frame.
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    _running = false;
  }
}

typedef _Request = ({String name, int screen, int? cacheHeight});
