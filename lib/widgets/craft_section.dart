import 'package:flutter/material.dart';

import '../core/breakpoints.dart';
import '../core/motion.dart';
import '../theme/app_theme.dart';

const Map<String, List<String>> skillGroups = {
  'Mobile Development': [
    'Flutter & Dart',
    'BLoC',
    'Clean Architecture',
    'Responsive UI',
  ],
  'Backend & Data': [
    'REST APIs',
    'Firebase',
    'WebSocket',
    'SQLite / Realm / Hive',
  ],
  'Engineering & Tools': [
    'Git / GitHub',
    'Dependency Injection',
    'Testing & Clean Code',
    'App Store & Play Store',
  ],
};

class CraftSection extends StatelessWidget {
  const CraftSection({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);
    final desktop = Breakpoints.isDesktop(context);

    final groups = [
      for (final e in skillGroups.entries)
        _SkillGroup(title: e.key, items: e.value),
    ];

    return ContentWidth(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: mobile ? 64 : 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('How I build', style: text.displayMedium),
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppType.measure),
              child: Text(
                'Clean Architecture, BLoC and dependency injection, so each '
                'app stays testable as it grows.',
                style: text.bodyLarge,
              ),
            ),
            SizedBox(height: mobile ? 48 : 72),
            if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < groups.length; i++) ...[
                    if (i > 0) const SizedBox(width: 48),
                    Expanded(child: groups[i]),
                  ],
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < groups.length; i++) ...[
                    if (i > 0) const SizedBox(height: 48),
                    groups[i],
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SkillGroup extends StatelessWidget {
  const _SkillGroup({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: text.displaySmall),
            ),
            const SizedBox(height: 20),
            for (final item in items) _SkillLine(item),
          ],
        ),
      ),
    );
  }
}

/// A plain line that shifts 4px right while hovered.
class _SkillLine extends StatefulWidget {
  const _SkillLine(this.label);

  final String label;

  @override
  State<_SkillLine> createState() => _SkillLineState();
}

class _SkillLineState extends State<_SkillLine> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: _hovered ? 4 : 0),
          duration: Motion.of(context, Motion.micro),
          curve: Motion.easeOut,
          builder: (context, dx, child) =>
              Transform.translate(offset: Offset(dx, 0), child: child),
          child:
              Text(widget.label, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ),
    );
  }
}
