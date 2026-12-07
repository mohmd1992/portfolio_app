import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/breakpoints.dart';
import 'core/motion.dart';
import 'core/perf_governor.dart';
import 'theme/app_theme.dart';
import 'widgets/about_section.dart';
import 'widgets/contact_section.dart';
import 'widgets/craft_section.dart';
import 'widgets/hero_section.dart';
import 'widgets/screenshot_precache.dart';
import 'widgets/tappable.dart';
import 'widgets/work_section.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts ship in assets/fonts; never fetch them at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  // Load them before the first frame (the HTML splash covers this) so text
  // never reflows when a font arrives.
  AppType.textTheme(1280);
  try {
    await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 3));
  } catch (_) {}
  runApp(const PortfolioApp());
}

class PortfolioApp extends StatelessWidget {
  const PortfolioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mohammad Samour | Flutter Developer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      // Re-derive the type scale from the viewport width.
      builder: (context, child) => Theme(
        data: AppTheme.themeFor(MediaQuery.sizeOf(context).width),
        child: child!,
      ),
      home: const HomePage(),
    );
  }
}

enum Section {
  hero('Home'),
  work('Work'),
  about('About'),
  craft('Craft'),
  contact('Contact');

  const Section(this.label);
  final String label;

  static const nav = [work, about, craft, contact];
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scroll = ScrollController();
  final _keys = {for (final s in Section.values) s: GlobalKey()};
  // Only the top bar listens, so a section change never rebuilds the page.
  final _active = ValueNotifier(Section.hero);
  final _governor = PerfGovernor.instance;

  // Section tops as scroll offsets, measured after layout and whenever the
  // content or viewport size changes, so scrolling only compares numbers.
  final _tops = <Section, double>{};

  // While a link-driven scroll runs, the target stays active.
  int _navToken = 0;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncActive);
    _scroll.addListener(_governor.noteScroll);
    _governor.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onMetrics();
      // Behind the splash: decode screenshots before they scroll in.
      if (mounted) ScreenshotPrecache.instance.start(context);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _active.dispose();
    super.dispose();
  }

  void _syncActive() {
    if (_navigating || !_scroll.hasClients) return;
    final next = _sectionAtScroll();
    _active.value = next;
  }

  void _onMetrics() {
    if (!mounted) return;
    _tops.clear();
    for (final s in Section.values) {
      final box = _keys[s]!.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      _tops[s] =
          RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    }
    _syncActive();
  }

  Section _sectionAtScroll() {
    final pos = _scroll.position;
    if (pos.maxScrollExtent > 0 && pos.pixels >= pos.maxScrollExtent - 1) {
      return Section.values.last;
    }
    final probe = pos.pixels + pos.viewportDimension * 0.35;
    var result = Section.hero;
    for (final s in Section.values) {
      final top = _tops[s];
      if (top != null && top <= probe) result = s;
    }
    return result;
  }

  Future<void> _goTo(Section s) async {
    final target = _keys[s]!.currentContext;
    if (target == null) return;
    final token = ++_navToken;
    _active.value = s;
    _navigating = true;
    await Scrollable.ensureVisible(
      target,
      duration: Motion.of(context, Motion.scroll),
      curve: Motion.standard,
    );
    if (!mounted || token != _navToken) return;
    _navigating = false;
    _syncActive();
  }

  void _openMenu() {
    final instant = reduceMotion(context);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close menu',
      barrierColor: Colors.transparent,
      transitionDuration: instant ? Duration.zero : Motion.ui,
      pageBuilder: (ctx, _, __) => _MenuSheet(
        active: _active.value,
        onSelect: (s) {
          Navigator.of(ctx).pop();
          _goTo(s);
        },
      ),
      transitionBuilder: (ctx, anim, _, child) {
        if (instant) return child;
        final curved = anim.drive(CurveTween(curve: Motion.standard));
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: curved
                .drive(Tween(begin: const Offset(0, -0.02), end: Offset.zero)),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LiteScope(
      governor: _governor,
      child: Scaffold(
        body: Column(
          children: [
            _TopBar(
              active: _active,
              onSelect: _goTo,
              onMenu: _openMenu,
            ),
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (_) {
                  _onMetrics();
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HeroSection(
                        key: _keys[Section.hero],
                        onSeeWork: () => _goTo(Section.work),
                      ),
                      WorkSection(
                        key: _keys[Section.work],
                        controller: _scroll,
                      ),
                      AboutSection(key: _keys[Section.about]),
                      CraftSection(key: _keys[Section.craft]),
                      ContactSection(key: _keys[Section.contact]),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar

const double _barHeight = 64;

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.active,
    required this.onSelect,
    required this.onMenu,
  });

  final ValueListenable<Section> active;
  final ValueChanged<Section> onSelect;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.limestone,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: SizedBox(
            height: _barHeight,
            child: Row(
              children: [
                // Pull the name flush with the content edge.
                Transform.translate(
                  offset: const Offset(-_BarButton.insetH, 0),
                  child: _BarButton(
                    label: 'Mohammad Samour',
                    semanticLabel: 'Mohammad Samour, back to top',
                    style: AppType.wordmark,
                    color: AppColors.basalt,
                    onTap: () => onSelect(Section.hero),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: mobile
                      ? Align(
                          alignment: Alignment.centerRight,
                          child: Transform.translate(
                            offset: const Offset(_BarButton.insetH, 0),
                            child: _BarButton(
                              label: 'Menu',
                              semanticLabel: 'Open menu',
                              color: AppColors.basalt,
                              onTap: onMenu,
                            ),
                          ),
                        )
                      : Transform.translate(
                          offset: const Offset(_BarButton.insetH, 0),
                          child: RepaintBoundary(
                            child: ValueListenableBuilder<Section>(
                              valueListenable: active,
                              builder: (context, active, _) => _NavLinks(
                                active: active,
                                onSelect: onSelect,
                              ),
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
  }
}

/// Right-aligned links with one underline that slides to the active link.
class _NavLinks extends StatefulWidget {
  const _NavLinks({required this.active, required this.onSelect});

  final Section active;
  final ValueChanged<Section> onSelect;

  @override
  State<_NavLinks> createState() => _NavLinksState();
}

class _NavLinksState extends State<_NavLinks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: Motion.ui, value: 1);
  late final Animation<double> _progress =
      CurvedAnimation(parent: _controller, curve: Motion.standard);
  int? _from;
  late int? _to = _indexOf(widget.active);

  static int? _indexOf(Section s) {
    final i = Section.nav.indexOf(s);
    return i < 0 ? null : i;
  }

  @override
  void didUpdateWidget(_NavLinks old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    _from = _to;
    _to = _indexOf(widget.active);
    if (reduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomMultiChildLayout(
      delegate: _NavLayoutDelegate(
        count: Section.nav.length,
        from: _from,
        to: _to,
        progress: _progress,
      ),
      children: [
        for (var i = 0; i < Section.nav.length; i++)
          LayoutId(
            id: i,
            child: _BarButton(
              label: Section.nav[i].label,
              selected: Section.nav[i] == widget.active,
              onTap: () => widget.onSelect(Section.nav[i]),
            ),
          ),
        LayoutId(
          id: _NavLayoutDelegate.underlineId,
          child: const ColoredBox(color: AppColors.rose),
        ),
      ],
    );
  }
}

class _NavLayoutDelegate extends MultiChildLayoutDelegate {
  _NavLayoutDelegate({
    required this.count,
    required this.from,
    required this.to,
    required this.progress,
  }) : super(relayout: progress);

  static const underlineId = 'underline';
  static const double _gap = 8;

  final int count;
  final int? from;
  final int? to;
  final Animation<double> progress;

  @override
  void performLayout(Size size) {
    final sizes = [
      for (var i = 0; i < count; i++)
        layoutChild(i, BoxConstraints.loose(size)),
    ];
    final total =
        sizes.fold<double>(0, (sum, s) => sum + s.width) + _gap * (count - 1);
    var x = math.max(0.0, size.width - total);
    final rects = <Rect>[];
    for (final s in sizes) {
      final offset = Offset(x, (size.height - s.height) / 2);
      positionChild(rects.length, offset);
      rects.add(offset & s);
      x += s.width + _gap;
    }

    // The underline sits just under the label text, inside the button box.
    Rect? lineFor(int? i) {
      if (i == null) return null;
      final r = rects[i];
      final textBottom = r.bottom - _BarButton.insetV;
      return Rect.fromLTRB(r.left + _BarButton.insetH, textBottom + 3,
          r.right - _BarButton.insetH, textBottom + 5);
    }

    final a = lineFor(from);
    final b = lineFor(to);
    var line = Rect.zero;
    if (a != null || b != null) {
      // Appearing or leaving grows from / shrinks to the link's center.
      final start =
          a ?? Rect.fromCenter(center: b!.center, width: 0, height: 2);
      final end = b ?? Rect.fromCenter(center: a!.center, width: 0, height: 2);
      line = Rect.lerp(start, end, progress.value)!;
    }
    layoutChild(underlineId, BoxConstraints.tight(line.size));
    positionChild(underlineId, line.topLeft);
  }

  @override
  bool shouldRelayout(_NavLayoutDelegate old) =>
      old.count != count ||
      old.from != from ||
      old.to != to ||
      old.progress != progress;
}

/// Text button with hover color and a 2px rose ring on keyboard focus.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.selected = false,
    this.style,
    this.color,
  });

  static const EdgeInsets _padding =
      EdgeInsets.symmetric(horizontal: 10, vertical: 8);
  static const double insetH = FocusRing.width + 10;
  static const double insetV = FocusRing.width + 8;

  final String label;
  final String? semanticLabel;
  final VoidCallback onTap;
  final bool selected;
  final TextStyle? style;

  /// Fixed text color. When null, the label is muted until hovered or selected.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.labelLarge!;
    return Tappable(
      label: semanticLabel ?? label,
      selected: selected,
      onTap: onTap,
      // At least 44px tall to tap; the ring and text stay their size.
      builder: (context, state) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: FocusRing(
            visible: state.focused,
            radius: 8,
            child: Padding(
              padding: _padding,
              child: AnimatedDefaultTextStyle(
                duration: Motion.of(context, Motion.micro),
                curve: Motion.easeOut,
                style: base.copyWith(
                  color: color ??
                      (selected || state.hovered
                          ? AppColors.basalt
                          : AppColors.mute),
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Mobile menu

class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.active, required this.onSelect});

  final Section active;
  final ValueChanged<Section> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.limestone,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: ContentWidth(
                child: SizedBox(
                  height: _barHeight,
                  child: Row(
                    children: [
                      Text(
                        'Mohammad Samour',
                        style: AppType.wordmark,
                      ),
                      const Spacer(),
                      Transform.translate(
                        offset: const Offset(_BarButton.insetH, 0),
                        child: _BarButton(
                          label: 'Close',
                          semanticLabel: 'Close menu',
                          color: AppColors.basalt,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in Section.nav)
                    Transform.translate(
                      offset: const Offset(-_BarButton.insetH, 0),
                      child: _BarButton(
                        label: s.label,
                        style: text.displaySmall,
                        color: s == active ? AppColors.rose : AppColors.basalt,
                        selected: s == active,
                        onTap: () => onSelect(s),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
