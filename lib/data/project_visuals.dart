import 'package:flutter/painting.dart';

import '../theme/app_theme.dart';

/// Per-app visuals, keyed by Project.name so the model stays untouched.
class ProjectVisual {
  const ProjectVisual({required this.accent});

  /// Brand-ish color used by the generated placeholder screen.
  final Color accent;
}

// TODO(visuals): placeholder accents. Replace with each app's real brand color.
const Map<String, ProjectVisual> projectVisuals = {
  'Gooolak': ProjectVisual(accent: Color(0xFF1F8A4C)),
  'DeliverIt': ProjectVisual(accent: Color(0xFFE4572E)),
  'DeliverIt Partner': ProjectVisual(accent: Color(0xFFD9822B)),
  'DeliverIt Driver': ProjectVisual(accent: Color(0xFFB5462B)),
  'Dr.Service': ProjectVisual(accent: Color(0xFF1D5FA8)),
  'Dr.Service Driver': ProjectVisual(accent: Color(0xFF2E4A7D)),
  'HiAiBox': ProjectVisual(accent: Color(0xFF6A4FC4)),
  'CleanOva': ProjectVisual(accent: Color(0xFF1B9AAA)),
  'CleanOva Companies': ProjectVisual(accent: Color(0xFF167A88)),
  'CleanOva Members': ProjectVisual(accent: Color(0xFF2FA58F)),
};

ProjectVisual visualFor(String name) =>
    projectVisuals[name] ?? const ProjectVisual(accent: AppColors.wadi);

/// Folder-safe name: "Dr.Service Driver" -> "dr-service-driver".
String projectSlug(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// assets/projects/<slug>/<n>.png
String screenshotPath(String name, [int n = 1]) =>
    'assets/projects/${projectSlug(name)}/$n.png';

/// Most screenshots one app can have: assets/projects/<slug>/1.png to 4.png.
const int maxScreens = 4;

/// Numbers of [name]'s screenshots that are in [assets], in order.
/// Missing files are skipped: [1, 2, 4] when 3.png isn't there.
List<int> screensFor(String name, Set<String> assets) => [
      for (var n = 1; n <= maxScreens; n++)
        if (assets.contains(screenshotPath(name, n))) n,
    ];

/// "DeliverIt Partner" -> "DP", "Gooolak" -> "G".
String monogram(String name) {
  final words =
      name.split(RegExp(r'[^A-Za-z0-9]+')).where((w) => w.isNotEmpty).toList();
  return words.take(2).map((w) => w[0].toUpperCase()).join();
}
