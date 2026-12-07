import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/breakpoints.dart';
import '../core/motion.dart';
import '../core/perf_governor.dart';
import '../data/project_visuals.dart';
import '../models/project.dart';
import '../theme/app_theme.dart';
import 'asset_index.dart';
import 'device_frame.dart';
import 'screen_gallery.dart';
import 'screenshot_precache.dart';
import 'store_pill.dart';
import 'tappable.dart';

/// One row in the work list: a single app, or a family that shares a name
/// prefix ("DeliverIt", "DeliverIt Partner", "DeliverIt Driver").
class AppGroup {
  AppGroup(Project first) : apps = [first];

  final List<Project> apps;

  String get name => apps.first.name;
  bool get isFamily => apps.length > 1;

  /// "Customer" for the base app, otherwise the suffix after the family name.
  String roleOf(int i) =>
      i == 0 ? 'Customer' : apps[i].name.substring(name.length).trim();

  /// Groups in list order. An app joins the first earlier group whose name
  /// it extends with a space ("Dr.Service" + " Driver").
  static List<AppGroup> fromProjects(List<Project> projects) {
    final groups = <AppGroup>[];
    for (final p in projects) {
      final family = groups.where((g) => p.name.startsWith('${g.name} '));
      if (family.isEmpty) {
        groups.add(AppGroup(p));
      } else {
        family.first.apps.add(p);
      }
    }
    return groups;
  }
}

class WorkSection extends StatefulWidget {
  const WorkSection({super.key, required this.controller});

  /// The page's scroll controller. One listener here feeds every row.
  final ScrollController controller;

  @override
  State<WorkSection> createState() => _WorkSectionState();
}

class _WorkSectionState extends State<WorkSection> {
  final _scroll = ValueNotifier<double>(0);
  late final List<AppGroup> _groups = AppGroup.fromProjects(projects);
  Set<String> _assets = loadedAssets ?? const {};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
    bundledAssets().then((a) {
      if (mounted) setState(() => _assets = a);
    });
  }

  @override
  void didUpdateWidget(WorkSection old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (widget.controller.hasClients) {
      _scroll.value = widget.controller.offset;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final pad = mobile ? 64.0 : 96.0;
    return ContentWidth(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Apps in production',
                  style: Theme.of(context).textTheme.displayMedium),
            ),
            SizedBox(height: mobile ? 48 : 80),
            for (var i = 0; i < _groups.length; i++) ...[
              if (i > 0) SizedBox(height: mobile ? 88 : 144),
              _WorkRow(
                group: _groups[i],
                flipped: i.isOdd,
                scroll: _scroll,
                assets: _assets,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkRow extends StatefulWidget {
  const _WorkRow({
    required this.group,
    required this.flipped,
    required this.scroll,
    required this.assets,
  });

  final AppGroup group;
  final bool flipped;
  final ValueListenable<double> scroll;
  final Set<String> assets;

  @override
  State<_WorkRow> createState() => _WorkRowState();
}

class _WorkRowState extends State<_WorkRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: Motion.reveal,
  );
  late final Animation<double> _wipe =
      _reveal.drive(CurveTween(curve: Motion.standard));
  bool _listening = false;
  int _selected = 0;

  // Parallax offset of the gallery, rounded to device pixels. It only
  // changes (and repaints) when the row is near the viewport and the
  // rounded value moves.
  final _shift = ValueNotifier<double>(0);
  final _visualKey = GlobalKey();
  bool _parallax = false;
  double _dpr = 1;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_updateShift);
    widget.scroll.addListener(_checkReveal);
    _listening = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkReveal());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dpr = MediaQuery.devicePixelRatioOf(context);
    _parallax = !reduceMotion(context) && !LiteMode.of(context);
    _updateShift();
    if (reduceMotion(context)) {
      _stopListening();
      _reveal.value = 1;
    }
  }

  @override
  void dispose() {
    _stopListening();
    widget.scroll.removeListener(_updateShift);
    _shift.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _stopListening() {
    if (!_listening) return;
    widget.scroll.removeListener(_checkReveal);
    _listening = false;
  }

  /// Starts the wipe once a quarter of the row is on screen.
  void _checkReveal() {
    if (!mounted || !_listening) return;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox) return;
    if (!box.hasSize || !viewport.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final bottom = top + box.size.height;
    final vh = viewport.size.height;
    final visible = math.min(bottom, vh) - math.max(top, 0.0);
    if (visible >= 0.25 * math.min(box.size.height, vh)) {
      _stopListening();
      _reveal.forward();
    }
  }

  static const double _maxShift = 24;

  /// -24 when the gallery's center is at the top of the viewport, 24 at
  /// the bottom, clamped beyond that.
  void _updateShift() {
    if (!mounted) return;
    if (!_parallax) {
      _shift.value = 0;
      return;
    }
    final box = _visualKey.currentContext?.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox) return;
    if (!box.attached || !box.hasSize || !viewport.hasSize) return;
    final center =
        box.localToGlobal(box.size.center(Offset.zero), ancestor: viewport).dy;
    final f = (center / viewport.size.height * 2 - 1).clamp(-1.0, 1.0);
    _shift.value = (f * _maxShift * _dpr).roundToDouble() / _dpr;
  }

  @override
  Widget build(BuildContext context) {
    final desktop = Breakpoints.isDesktop(context);
    final group = widget.group;

    final text = _RowText(
      group: group,
      selected: _selected,
      onSelect: (i) => setState(() => _selected = i),
    );

    final visual = LayoutBuilder(
        key: _visualKey,
        builder: (context, c) {
          // Layout moved the gallery (resize, family switch): re-aim parallax.
          WidgetsBinding.instance.addPostFrameCallback((_) => _updateShift());
          // One layout per family member; the parallax box fits the largest,
          // so switching members never moves the row.
          final layouts = [
            for (final app in group.apps)
              GalleryLayout.of(
                maxWidth: c.maxWidth,
                count: screensFor(app.name, widget.assets).length,
                desktop: desktop,
                // Side devices fan away from the text.
                frontOnRight: desktop && !widget.flipped,
              ),
          ];
          // Decode every member's screenshots ahead, at the size drawn.
          final dpr = MediaQuery.devicePixelRatioOf(context);
          for (var i = 0; i < group.apps.length; i++) {
            final h = screenDecodeHeight(
                DeviceFrame.screenHeightFor(layouts[i].deviceWidth), dpr);
            for (final n in screensFor(group.apps[i].name, widget.assets)) {
              ScreenshotPrecache.instance.request(group.apps[i].name, n, h);
            }
          }
          final box = Size(
            layouts.map((l) => l.size.width).reduce(math.max),
            layouts.map((l) => l.size.height).reduce(math.max),
          );
          final app = group.apps[_selected];
          final current = ValueKey<String>(app.name);

          return Center(
            child: SizedBox.fromSize(
              size: box,
              // Own layer: a parallax step repaints only this transform.
              child: RepaintBoundary(
                child: Flow(
                  clipBehavior: Clip.none,
                  delegate: _ParallaxDelegate(shift: _shift, childSize: box),
                  children: [
                    // Own layer: parallax only moves it, never repaints it.
                    RepaintBoundary(
                      child: AnimatedSwitcher(
                        duration: Motion.of(context, Motion.ui),
                        layoutBuilder: (cur, previous) => Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [...previous, if (cur != null) cur],
                        ),
                        // Fade-through: the outgoing set fades out in the first
                        // half, the incoming one in during the second, so two
                        // sets are never seen at once. Same wrappers for both, so
                        // the outgoing one keeps its state while it fades.
                        transitionBuilder: (child, animation) {
                          final out = child.key != current;
                          return IgnorePointer(
                            ignoring: out,
                            child: ExcludeFocus(
                              excluding: out,
                              child: ExcludeSemantics(
                                excluding: out,
                                child: FadeTransition(
                                  opacity: animation.drive(_fadeThrough),
                                  child: child,
                                ),
                              ),
                            ),
                          );
                        },
                        child: ScreenGallery(
                          key: current,
                          name: app.name,
                          screens: screensFor(app.name, widget.assets),
                          layout: layouts[_selected],
                          wipe: _wipe,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        });

    // Tab order follows what's seen: left column first on desktop,
    // top first on smaller screens.
    Widget part(double order, Widget child) => FocusTraversalOrder(
          order: NumericFocusOrder(order),
          child: FocusTraversalGroup(child: child),
        );
    final visualFirst = !desktop || !widget.flipped;

    final Widget row;
    if (desktop) {
      final children = <Widget>[
        Expanded(flex: 6, child: part(visualFirst ? 0 : 1, visual)),
        const SizedBox(width: 72),
        Expanded(flex: 5, child: part(visualFirst ? 1 : 0, text)),
      ];
      row = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: widget.flipped ? children.reversed.toList() : children,
      );
    } else {
      row = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          part(0, visual),
          const SizedBox(height: 48),
          part(1, text),
        ],
      );
    }
    return RepaintBoundary(
      child: FocusTraversalGroup(policy: OrderedTraversalPolicy(), child: row),
    );
  }
}

final Animatable<double> _fadeThrough =
    CurveTween(curve: const Interval(0.5, 1, curve: Motion.easeOut));

// ---------------------------------------------------------------------------
// Text side

class _RowText extends StatelessWidget {
  const _RowText({
    required this.group,
    required this.selected,
    required this.onSelect,
  });

  final AppGroup group;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = group.apps[selected];

    final details = Column(
      key: ValueKey<String>(app.name),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (app.status != 'Published') ...[
          Text(_sentenceCase(app.status),
              style: text.labelMedium?.copyWith(color: AppColors.wadi)),
          const SizedBox(height: 12),
        ],
        Text(app.description, style: text.bodyLarge),
        const SizedBox(height: 16),
        Text(
          app.stack.join(', '),
          style: text.bodyMedium?.copyWith(color: AppColors.mute),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (app.androidUrl != null)
              StorePill(
                icon: Icons.android_rounded,
                label: 'Google Play',
                url: app.androidUrl!,
                semanticLabel: '${app.name} on Google Play',
              ),
            if (app.iosUrl != null)
              StorePill(
                icon: Icons.apple,
                label: 'App Store',
                url: app.iosUrl!,
                semanticLabel: '${app.name} on the App Store',
              ),
            if (app.huaweiUrl != null)
              StorePill(
                icon: Icons.apps_rounded,
                label: 'AppGallery',
                url: app.huaweiUrl!,
                semanticLabel: '${app.name} on AppGallery',
              ),
          ],
        ),
      ],
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppType.measure),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(group.name, style: text.displaySmall),
          ),
          const SizedBox(height: 8),
          Text(
            '${app.role}. ${app.platforms.join(', ')}',
            style: text.labelSmall,
          ),
          const SizedBox(height: 20),
          if (group.isFamily) ...[
            _Segments(
              labels: [
                for (var i = 0; i < group.apps.length; i++) group.roleOf(i),
              ],
              selected: selected,
              onSelect: onSelect,
            ),
            const SizedBox(height: 24),
          ],
          // Text and store links switch together. The outgoing version is
          // dropped at once and only the incoming one fades in, so two
          // versions never overlap; the height eases so the page doesn't jump.
          // Instant under reduced motion.
          AnimatedSize(
            duration: Motion.of(context, _resize),
            curve: Motion.standard,
            alignment: Alignment.topLeft,
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.micro),
              switchInCurve: Motion.easeOut,
              layoutBuilder: (current, previous) =>
                  current ?? const SizedBox.shrink(),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: details,
            ),
          ),
        ],
      ),
    );
  }

  static const Duration _resize = Duration(milliseconds: 200);

  static String _sentenceCase(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();
}

/// Segmented row: Customer / Partner / Driver.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    // A pill on one line; wraps (as a rounded box) on narrow screens with
    // large text instead of overflowing.
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
      ),
      child: Wrap(
        runSpacing: 4,
        children: [
          for (var i = 0; i < labels.length; i++)
            _Segment(
              label: labels[i],
              selected: i == selected,
              onTap: () => onSelect(i),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: '$label app',
      selected: selected,
      onTap: onTap,
      builder: (context, state) => AnimatedContainer(
        duration: Motion.of(context, Motion.micro),
        curve: Motion.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.basalt
              : AppColors.basalt.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: state.focused ? AppColors.rose : const Color(0x00000000),
            width: FocusRing.width,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected
                    ? AppColors.limestone
                    : (state.hovered ? AppColors.basalt : AppColors.mute),
              ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Visual side

/// Shifts the whole gallery with scroll (max +-24px). Painted through a
/// Flow so parallax never triggers a rebuild.
class _ParallaxDelegate extends FlowDelegate {
  _ParallaxDelegate({required this.shift, required this.childSize})
      : super(repaint: shift);

  final ValueListenable<double> shift;
  final Size childSize;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(childSize);

  @override
  void paintChildren(FlowPaintingContext context) {
    context.paintChild(0,
        transform: Matrix4.translationValues(0, shift.value, 0));
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) =>
      old.shift != shift || old.childSize != childSize;
}
