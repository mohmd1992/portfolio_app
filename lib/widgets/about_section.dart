import 'package:flutter/material.dart';

import '../core/breakpoints.dart';
import '../theme/app_theme.dart';

/// Set to false to leave the employer's name off the page.
const bool kShowEmployer = true;

/// Name the About section gives for the current employer.
const String kEmployer = 'Nafith Logistics International';

/// The About copy, with or without the employer's name.
String aboutText({bool showEmployer = kShowEmployer}) {
  const apps = 'DeliverIt, Dr.Service, Gooolak and HiAiBox';
  final employer = showEmployer ? kEmployer : 'a logistics company';
  return "I'm a Flutter developer in Amman with more than five years of "
      'experience, shipping apps to Google Play, the App Store and '
      "AppGallery. Since 2022 I've worked at $employer, and I build "
      'freelance apps alongside: $apps.';
}

/// Two sentences about who's behind the apps. No cards: a heading and a
/// paragraph, like the rest of the page.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);
    final width = MediaQuery.sizeOf(context).width;

    return ContentWidth(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: mobile ? 64 : 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('About', style: text.displayMedium),
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              // About 62 characters at the larger size.
              constraints: const BoxConstraints(maxWidth: 640),
              child: Text(
                aboutText(),
                style: AppType.body(AppType.fluid(width, 19, 22)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
