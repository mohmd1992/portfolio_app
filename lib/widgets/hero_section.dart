import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/breakpoints.dart';
import '../core/motion.dart';
import '../models/project.dart';
import '../theme/app_theme.dart';
import 'device_frame.dart';
import 'phone_stage.dart';
import 'pill_button.dart';

const _headline = '5+ years building Flutter apps, live on Google Play, '
    'the App Store and AppGallery.';
const _name = 'Mohammad Samour';
const _role = 'Senior Flutter Developer in Amman';
const _sub = 'Apps in production across delivery, roadside assistance, '
    'football and trucking.';
const _email = 'mohmd_saleem1992@yahoo.com';

/// Load sequence timing, in ms of one 1400ms controller.
const double _total = 1400;
const double _lineStagger = 90;
const double _lineDuration = 700;
const double _phoneStart = 600;
const Curve _overshoot = Cubic(0.34, 1.3, 0.64, 1);

Animatable<double> _window(double startMs, double endMs,
        [Curve curve = Curves.linear]) =>
    CurveTween(
      curve: Interval(
        (startMs / _total).clamp(0.0, 1.0),
        (endMs / _total).clamp(0.0, 1.0),
        curve: curve,
      ),
    );

class HeroSection extends StatefulWidget {
  const HeroSection({super.key, required this.onSeeWork});

  final VoidCallback onSeeWork;

  @override
  State<HeroSection> createState() => _HeroSectionState();
}

class _HeroSectionState extends State<HeroSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;
  bool _playing = false;

  // Only apps that are actually in the stores.
  late final List<Project> _live =
      projects.where((p) => p.status == 'Published').toList();

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((s) {
      if (s == AnimationStatus.completed && !_playing) {
        setState(() => _playing = true);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _playing = true;
      _intro.value = 1;
    } else if (!_started) {
      _started = true;
      _run();
    }
  }

  Future<void> _run() async {
    // Line breaks are measured, so wait for the display font first.
    try {
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (mounted && _intro.value < 1) _intro.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _openEmail() => launchUrl(Uri(scheme: 'mailto', path: _email));

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final twoColumns = Breakpoints.isDesktop(context);
    final text = Theme.of(context).textTheme;
    final fade = _intro.drive(_window(300, 900, Motion.easeOut));

    // Each column is its own focus group: buttons first, then indicators.
    final copy = FocusTraversalGroup(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The identity line is the first item of the stagger,
        // the headline's lines follow it.
        RepaintBoundary(
          child: _Identity(progress: _intro),
        ),
        SizedBox(height: mobile ? 20 : 24),
        RepaintBoundary(
          child:
              _RevealHeadline(text: _headline, progress: _intro, firstIndex: 1),
        ),
        const SizedBox(height: 28),
        FadeTransition(
          opacity: fade,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppType.measure),
            child: Text(_sub, style: text.bodyLarge),
          ),
        ),
        const SizedBox(height: 36),
        FadeTransition(
          opacity: fade,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PillButton(label: 'See the apps', onPressed: widget.onSeeWork),
              PillButton(
                label: 'Email me',
                variant: PillVariant.outlined,
                link: true,
                onPressed: _openEmail,
              ),
            ],
          ),
        ),
        const SizedBox(height: 48),
        FadeTransition(
          opacity: fade,
          child: _Stats(
            progress:
                _intro.drive(_window(_phoneStart, _total, Motion.easeOut)),
            stats: [
              (value: _live.length, suffix: '', label: 'apps live'),
              (value: 3, suffix: '', label: 'app stores'),
            ],
          ),
        ),
      ],
    ));

    return ContentWidth(
      child: Padding(
        padding:
            EdgeInsets.only(top: mobile ? 40 : 72, bottom: mobile ? 64 : 96),
        child: LayoutBuilder(builder: (context, c) {
          final screenH = MediaQuery.sizeOf(context).height;
          final phoneWidth = twoColumns
              ? ((screenH - 260) * DeviceFrame.aspect).clamp(240.0, 320.0)
              : math.min(c.maxWidth * 0.72, 300.0);
          final stage = FocusTraversalGroup(
              child: RepaintBoundary(
            child: _Rise(
              progress: _intro,
              child: PhoneStage(
                apps: _live,
                width: phoneWidth,
                playing: _playing,
              ),
            ),
          ));
          if (twoColumns) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: copy),
                const SizedBox(width: 64),
                stage,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copy,
              const SizedBox(height: 64),
              Center(child: stage),
            ],
          );
        }),
      ),
    );
  }
}

/// Phone rises into place with a slight overshoot.
class _Rise extends StatelessWidget {
  const _Rise({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rise = progress.drive(_window(_phoneStart, _total, _overshoot));
    return FadeTransition(
      opacity: progress.drive(_window(_phoneStart, _phoneStart + 400)),
      child: AnimatedBuilder(
        animation: rise,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - rise.value) * 80),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

/// Slides [child] up out of a mask, as item [index] of the hero stagger.
class _MaskSlide extends StatelessWidget {
  const _MaskSlide({
    required this.progress,
    required this.index,
    required this.fontSize,
    required this.child,
  });

  final Animation<double> progress;
  final int index;

  /// Sizes the mask's overhang, so glyphs aren't cut at rest.
  final double fontSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = index * _lineStagger;
    return ClipRect(
      clipper: _GlyphClip(fontSize),
      child: SlideTransition(
        position: progress
            .drive(_window(start, start + _lineDuration, Motion.standard))
            .drive(
                Tween<Offset>(begin: const Offset(0, 1.45), end: Offset.zero)),
        child: child,
      ),
    );
  }
}

/// Width of [text] laid out on one line.
double _textWidth(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

/// "Mohammad Samour | Senior Flutter Developer in Amman" on one baseline,
/// split by a hairline. Stacks, without the hairline, on mobile or
/// wherever the single line would not fit.
class _Identity extends StatelessWidget {
  const _Identity({required this.progress});

  final Animation<double> progress;

  static const double _gap = 16;

  @override
  Widget build(BuildContext context) {
    final vw = MediaQuery.sizeOf(context).width;
    final mobile = Breakpoints.isMobile(context);
    final scaler = MediaQuery.textScalerOf(context);
    final nameSize = AppType.fluid(vw, 28, 32);
    final nameStyle = AppType.display(nameSize, weight: FontWeight.w700);
    final roleStyle =
        AppType.label(AppType.fluid(vw, 15, 16), color: AppColors.mute);

    return LayoutBuilder(builder: (context, c) {
      final inline = !mobile &&
          _textWidth(_name, nameStyle, scaler) +
                  2 * _gap +
                  1 +
                  _textWidth(_role, roleStyle, scaler) <=
              c.maxWidth;
      final name = Text(_name, style: nameStyle);
      final role = Text(_role, style: roleStyle);

      final Widget line;
      if (inline) {
        // Hairline stands on the baseline, as tall as the name's capitals.
        final h = scaler.scale(nameSize) * 0.72;
        line = Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            name,
            const SizedBox(width: _gap),
            Baseline(
              baseline: h,
              baselineType: TextBaseline.alphabetic,
              child: SizedBox(
                width: 1,
                height: h,
                child: const ColoredBox(color: AppColors.line),
              ),
            ),
            const SizedBox(width: _gap),
            Flexible(child: role),
          ],
        );
      } else {
        line = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [name, const SizedBox(height: 4), role],
        );
      }
      return _MaskSlide(
        progress: progress,
        index: 0,
        fontSize: nameSize,
        child: line,
      );
    });
  }
}

/// Headline split into its rendered lines; each slides up out of a mask.
class _RevealHeadline extends StatefulWidget {
  const _RevealHeadline({
    required this.text,
    required this.progress,
    this.firstIndex = 0,
  });

  final String text;
  final Animation<double> progress;

  /// Stagger slot of the first line.
  final int firstIndex;

  @override
  State<_RevealHeadline> createState() => _RevealHeadlineState();
}

class _RevealHeadlineState extends State<_RevealHeadline> {
  @override
  void initState() {
    super.initState();
    // Re-split when a web font finishes loading and metrics change.
    PaintingBinding.instance.systemFonts.addListener(_onFonts);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onFonts);
    super.dispose();
  }

  void _onFonts() {
    if (mounted) setState(() {});
  }

  static List<String> _split(
      String text, TextStyle style, double maxWidth, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth);
    // Hit-test the left edge of each line to find where it starts.
    // (getLineBoundary is ambiguous at line starts on web.)
    final starts = <int>[
      for (final m in painter.computeLineMetrics())
        painter
            .getPositionForOffset(
                Offset(0, m.baseline - m.ascent + m.height / 2))
            .offset,
      text.length,
    ];
    final lines = <String>[
      for (var i = 0; i < starts.length - 1; i++)
        text.substring(starts[i], math.max(starts[i], starts[i + 1])).trim(),
    ];
    painter.dispose();
    return lines.where((l) => l.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    // clamp(31px, 4.4vw, 60px), line-height 1.05, at most ~16em wide.
    // 31, not 34, keeps the headline to 4 lines at 375px.
    final size = (MediaQuery.sizeOf(context).width * 0.044).clamp(31.0, 60.0);
    final style = AppType.display(size).copyWith(height: 1.05);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, c) {
      final maxWidth = math.min(c.maxWidth, scaler.scale(size) * 16);
      final lines = _split(widget.text, style, maxWidth, scaler);
      return Semantics(
        header: true,
        label: widget.text,
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < lines.length; i++)
                _MaskSlide(
                  progress: widget.progress,
                  index: widget.firstIndex + i,
                  fontSize: size,
                  child: Text(
                    lines[i],
                    style: style,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

/// Line mask, inflated so ascenders and descenders aren't cut at rest.
class _GlyphClip extends CustomClipper<Rect> {
  const _GlyphClip(this.fontSize);

  final double fontSize;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-fontSize * 0.1, -fontSize * 0.2,
      size.width + fontSize * 0.1, size.height + fontSize * 0.25);

  @override
  bool shouldReclip(_GlyphClip old) => old.fontSize != fontSize;
}

typedef _Stat = ({int value, String suffix, String label});

/// Plain-text numbers that count up once with the load sequence.
class _Stats extends StatelessWidget {
  const _Stats({required this.progress, required this.stats});

  final Animation<double> progress;
  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final number = text.displaySmall
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return Wrap(
      spacing: 40,
      runSpacing: 20,
      children: [
        for (final s in stats)
          Semantics(
            label: '${s.value}${s.suffix} ${s.label}',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: progress,
                    builder: (context, _) => Text(
                      '${(s.value * progress.value).round()}${s.suffix}',
                      style: number,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(s.label,
                      style: text.bodyMedium?.copyWith(color: AppColors.mute)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
