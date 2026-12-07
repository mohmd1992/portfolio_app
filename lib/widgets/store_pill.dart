import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/motion.dart';
import '../theme/app_theme.dart';
import 'tappable.dart';

/// Opens [url] in the external app (store, mail, browser), only if launchable.
Future<void> openExternal(String url) async {
  final uri = Uri.parse(url);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Outlined store pill. On hover a basalt fill sweeps in from the left.
class StorePill extends StatelessWidget {
  const StorePill({
    super.key,
    required this.icon,
    required this.label,
    required this.url,
    required this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final String url;
  final String semanticLabel;

  Widget _content(BuildContext context, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style:
                Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final pill = BorderRadius.circular(999);
    const padding = EdgeInsets.symmetric(horizontal: 18);

    final base = Container(
      height: 44,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: pill,
        border: Border.all(color: AppColors.basalt, width: 1.5),
      ),
      child: Align(
        widthFactor: 1,
        child: _content(context, AppColors.basalt),
      ),
    );

    final fill = Container(
      padding: padding,
      decoration: BoxDecoration(color: AppColors.basalt, borderRadius: pill),
      child: Align(
        widthFactor: 1,
        child: _content(context, AppColors.limestone),
      ),
    );

    return Tappable(
      label: semanticLabel,
      link: true,
      onTap: () => openExternal(url),
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: 999,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: state.hovered ? 1 : 0),
            duration: Motion.of(context, Motion.ui),
            curve: Motion.standard,
            child: fill,
            builder: (context, t, fill) => Stack(
              children: [
                base,
                if (t > 0)
                  Positioned.fill(
                    child: ClipRect(clipper: _SweepClip(t), child: fill),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SweepClip extends CustomClipper<Rect> {
  const _SweepClip(this.t);

  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * t, size.height);

  @override
  bool shouldReclip(_SweepClip old) => old.t != t;
}
