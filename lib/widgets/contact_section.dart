import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/breakpoints.dart';
import '../core/motion.dart';
import '../theme/app_theme.dart';
import 'store_pill.dart' show openExternal;
import 'tappable.dart';

/// Same addresses and URLs as the old ContactScreen.
const contactEmail = 'mohmd_saleem1992@yahoo.com';
const _emailUrl = 'mailto:mohmd_saleem1992@yahoo.com';

const List<({String label, String value, String url})> contactLinks = [
  (
    label: 'LinkedIn',
    value: 'linkedin.com/in/mohmd-saleem-777140162',
    url: 'https://www.linkedin.com/in/mohmd-saleem-777140162/',
  ),
  (
    label: 'GitHub',
    value: 'github.com/mohmd1992',
    url: 'https://github.com/mohmd1992',
  ),
  (
    label: 'WhatsApp',
    value: '+962 788033225',
    url: 'https://wa.me/962788033225',
  ),
  (
    label: 'Phone',
    value: '+962 788033225',
    url: 'tel:+962788033225',
  ),
];

/// Text on basalt that still passes AA at 14px.
final _dim = AppColors.limestone.withValues(alpha: 0.72);
final _hairline = AppColors.limestone.withValues(alpha: 0.16);

class ContactSection extends StatelessWidget {
  const ContactSection({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);
    final desktop = Breakpoints.isDesktop(context);
    const onDark = AppColors.limestone;

    const email = _EmailLink();
    const copy = _CopyEmailButton();

    return ColoredBox(
      color: AppColors.basalt,
      child: ContentWidth(
        child: Padding(
          padding: EdgeInsets.only(
            top: mobile ? 72 : 120,
            bottom: mobile ? 40 : 56,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text("Let's talk about your app.",
                    style: text.displayMedium?.copyWith(color: onDark)),
              ),
              SizedBox(height: mobile ? 40 : 64),
              if (desktop)
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: email),
                    SizedBox(width: 32),
                    copy,
                  ],
                )
              else
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [email, SizedBox(height: 20), copy],
                ),
              SizedBox(height: mobile ? 56 : 88),
              for (final link in contactLinks)
                _ContactRow(
                    label: link.label, value: link.value, url: link.url),
              SizedBox(height: mobile ? 56 : 88),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: _hairline)),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text('Built with Flutter Web.',
                      style: text.bodySmall?.copyWith(color: _dim)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The address, as large as its width allows. Underline draws on hover/focus.
class _EmailLink extends StatelessWidget {
  const _EmailLink();

  @override
  Widget build(BuildContext context) {
    // Laid out at 120px, then scaled down to fit the available width.
    const size = 120.0;
    const thickness = size * 0.045;
    final style = AppType.display(size, weight: FontWeight.w700)
        .copyWith(color: AppColors.limestone);

    return Tappable(
      label: 'Email $contactEmail',
      link: true,
      onTap: () => openExternal(_emailUrl),
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: 8,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: state.hovered || state.focused ? 1 : 0),
              duration: Motion.of(context, Motion.ui),
              curve: Motion.standard,
              builder: (context, t, child) => CustomPaint(
                foregroundPainter:
                    _UnderlinePainter(progress: t, thickness: thickness),
                child: child,
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: thickness * 3),
                child: Text(contactEmail, style: style, maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faint resting line, with a rose line drawn left to right over it.
class _UnderlinePainter extends CustomPainter {
  const _UnderlinePainter({required this.progress, required this.thickness});

  final double progress;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - thickness;
    canvas.drawRect(
      Rect.fromLTWH(0, y, size.width, thickness),
      Paint()..color = AppColors.limestone.withValues(alpha: 0.18),
    );
    if (progress > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width * progress, thickness),
        Paint()..color = AppColors.rose,
      );
    }
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) =>
      old.progress != progress || old.thickness != thickness;
}

/// Outlined pill on basalt. Copies the address and shows a toast.
class _CopyEmailButton extends StatefulWidget {
  const _CopyEmailButton();

  @override
  State<_CopyEmailButton> createState() => _CopyEmailButtonState();
}

class _CopyEmailButtonState extends State<_CopyEmailButton> {
  OverlayEntry? _toast;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    _toast?.remove();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(const ClipboardData(text: contactEmail));
    if (!mounted) return;
    _toastTimer?.cancel();
    _toast?.remove();
    final entry = OverlayEntry(builder: (_) => const _Toast('Email copied'));
    _toast = entry;
    Overlay.of(context).insert(entry);
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      entry.remove();
      if (_toast == entry) _toast = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pill = BorderRadius.circular(999);
    return Tappable(
      label: 'Copy email address',
      onTap: _copy,
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: 999,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.micro),
            curve: Motion.easeOut,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 26),
            decoration: BoxDecoration(
              borderRadius: pill,
              color: AppColors.limestone
                  .withValues(alpha: state.hovered ? 0.1 : 0),
              border: Border.all(color: AppColors.limestone, width: 1.5),
            ),
            child: Align(
              widthFactor: 1,
              child: Text(
                'Copy email',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: AppColors.limestone),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small pill at the bottom of the screen. Fades in, then out.
class _Toast extends StatefulWidget {
  const _Toast(this.message);

  final String message;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Motion.ui);
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _hide = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      if (reduceMotion(context)) {
        _c.value = 0;
      } else {
        _c.reverse();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = _c.drive(CurveTween(curve: Motion.standard));
    return Positioned(
        left: 0,
        right: 0,
        bottom: 32 + MediaQuery.paddingOf(context).bottom,
        child: IgnorePointer(
          // Overlay entries sit outside the Scaffold's Material; this gives
          // the text its theme style instead of the debug fallback.
          child: Material(
            type: MaterialType.transparency,
            child: Center(
              child: FadeTransition(
                opacity: curved,
                child: SlideTransition(
                  position: curved.drive(
                      Tween(begin: const Offset(0, 0.3), end: Offset.zero)),
                  child: Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Text(
                        widget.message,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ));
  }
}

/// Plain text row: label, then the value. Opens the link via url_launcher.
class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.label,
    required this.value,
    required this.url,
  });

  final String label;
  final String value;
  final String url;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _hairline)),
      ),
      child: Tappable(
        label: '$label, $value',
        link: true,
        onTap: () => openExternal(url),
        builder: (context, state) => FocusRing(
          visible: state.focused,
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(label,
                      style: text.labelLarge?.copyWith(color: _dim)),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: text.bodyLarge?.copyWith(
                      color: AppColors.limestone,
                      decoration: state.hovered
                          ? TextDecoration.underline
                          : TextDecoration.none,
                      decorationColor: AppColors.limestone,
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
