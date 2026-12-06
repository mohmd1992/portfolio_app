import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/terminal_block.dart';

class SkillsScreen extends StatelessWidget {
  const SkillsScreen({super.key});

  static const Map<String, List<Map<String, Object>>> groups = {
    'Mobile Development': [
      {'name': 'Flutter & Dart'},
      {'name': 'BLoC / Riverpod / Provider'},
      {'name': 'Clean Architecture'},
      {'name': 'Responsive UI'},
    ],

    'Backend & Data': [
      {'name': 'REST APIs'},
      {'name': 'Firebase'},
      {'name': 'WebSocket'},
      {'name': 'SQLite / Realm'},
    ],

    'Engineering & Tools': [
      {'name': 'Git / GitHub'},
      {'name': 'Dependency Injection'},
      {'name': 'Testing & Clean Code'},
      {'name': 'App Store & Play Store'},
    ],
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 100),
        children: [
          Text('My Skills', style: Theme.of(context).textTheme.displayLarge?.copyWith(fontSize: 26)),
          const SizedBox(height: 4),
          Text('# skills --list --verbose', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 24),
          ...groups.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: TerminalBlock(
                promptLabel: entry.key,
                child: Column(
                  children: entry.value
                      .map((s) => _SkillBar(name: s['name'] as String))
                      .toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillBar extends StatelessWidget {
  final String name;
  const _SkillBar({required this.name});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('▸ ', style: TextStyle(color: AppColors.accent, fontSize: 14)),
          Expanded(
            child: Text(name,
                style: Theme.of(context)
                    .textTheme
                    .displayLarge
                    ?.copyWith(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
