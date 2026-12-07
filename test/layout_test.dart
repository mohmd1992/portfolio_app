import 'package:dev_portfolio/core/perf_governor.dart';
import 'package:dev_portfolio/main.dart';
import 'package:dev_portfolio/models/project.dart';
import 'package:dev_portfolio/theme/app_theme.dart';
import 'package:dev_portfolio/widgets/about_section.dart';
import 'package:dev_portfolio/widgets/asset_index.dart';
import 'package:dev_portfolio/widgets/craft_section.dart';
import 'package:dev_portfolio/widgets/device_frame.dart';
import 'package:dev_portfolio/widgets/hero_section.dart';
import 'package:dev_portfolio/widgets/screen_gallery.dart';
import 'package:dev_portfolio/widgets/screenshot_precache.dart';
import 'package:dev_portfolio/widgets/tappable.dart';
import 'package:dev_portfolio/widgets/work_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// QA for the one-page site: layout at the target widths and text scales,
/// keyboard order and activation, semantics labels, reduced motion.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    // Real font metrics, from assets/fonts, so overflow checks are honest.
    AppType.textTheme(1280);
    await GoogleFonts.pendingFonts();
    // Load the asset index for real, outside fake time, so the Work rows
    // build their screenshot galleries in the first frame.
    await bundledAssets();
  });

  Future<void> pumpSite(WidgetTester tester, double width,
      {double textScale = 1, bool reduceMotion = false}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    await tester.pumpWidget(const PortfolioApp());
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200)); // hero sequence
    }
  }

  // Unmount so the phone's cycling timer is cancelled.
  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  for (final width in [360.0, 390.0, 768.0, 1440.0, 1920.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no overflow at ${width.toInt()}px, text x$scale',
          (tester) async {
        await pumpSite(tester, width, textScale: scale);
        // The whole page is laid out (SingleChildScrollView), so any
        // overflow anywhere has already been reported. Scroll through too.
        final scroll = find.byType(SingleChildScrollView);
        for (var i = 0; i < 12; i++) {
          await tester.drag(scroll, const Offset(0, -700));
          await tester.pump(const Duration(milliseconds: 900));
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  }

  for (final width in [360.0, 390.0]) {
    testWidgets('tap targets are at least 44px at ${width.toInt()}px',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSite(tester, width);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      semantics.dispose();
      await unmount(tester);
    });
  }

  testWidgets('Tab order follows the page, top to bottom', (tester) async {
    await pumpSite(tester, 1440);
    final content = tester.renderObject<RenderBox>(find
        .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Column))
        .first);

    final labels = <String>[];
    final seen = <FocusNode>{};
    var lastY = double.negativeInfinity;
    for (var i = 0; i < 80; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final node = FocusManager.instance.primaryFocus;
      final ctx = node?.context;
      final tappable = ctx?.findAncestorWidgetOfExactType<Tappable>();
      if (tappable == null) continue;
      if (!seen.add(node!)) break; // wrapped around
      labels.add(tappable.label);

      final box = ctx!.findRenderObject()! as RenderBox;
      final inContent = _isDescendant(box, content);
      final y = inContent
          ? box.localToGlobal(Offset.zero, ancestor: content).dy
          : -1.0; // top bar
      expect(y, greaterThanOrEqualTo(lastY - 40),
          reason: '"${tappable.label}" comes before something above it. '
              'Order so far: $labels');
      lastY = y;
    }
    expect(labels.take(7), [
      'Mohammad Samour, back to top',
      'Work',
      'About',
      'Craft',
      'Contact',
      'See the apps',
      'Email me',
    ]);
    expect(labels, contains('Copy email address'));
    expect(labels.last, 'Phone, +962 788033225');
    await unmount(tester);
  });

  testWidgets('Enter on a nav link scrolls to its section', (tester) async {
    await pumpSite(tester, 1440);
    final controller = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!;
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // ... to "Contact"
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.offset, controller.position.maxScrollExtent);

    await unmount(tester);
  });

  testWidgets('screen reader labels', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpSite(tester, 1440);
    for (final label in [
      'Mohammad Samour, back to top',
      'Work',
      'See the apps',
      'Email me',
      'DeliverIt on Google Play',
      'Dr.Service on the App Store',
      'HiAiBox on Google Play',
      'Partner app',
      'Gooolak app on a phone', // hero
      'Gooolak screen 1 of 3',
      'Gooolak screen 2 of 3',
      'DeliverIt screen 4 of 4',
      'Dr.Service screen 3 of 3',
      'Show HiAiBox screen 2 of 4',
      'Email mohmd_saleem1992@yahoo.com',
      'Copy email address',
      'LinkedIn, linkedin.com/in/mohmd-saleem-777140162',
    ]) {
      expect(find.bySemanticsLabel(label), findsWidgets, reason: label);
    }
    // Every control exposes a tap action, not just a label.
    final node = tester.getSemantics(find.bySemanticsLabel('Email me').first);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();
    await unmount(tester);
  });

  testWidgets('reduced motion: nothing animates on load or scroll',
      (tester) async {
    await pumpSite(tester, 1440, reduceMotion: true);
    expect(tester.binding.hasScheduledFrame, isFalse,
        reason: 'something is still animating after load');
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -1500));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse,
        reason: 'something animates on scroll');
    // The phone does not cycle on its own.
    await tester.pump(const Duration(seconds: 10));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await unmount(tester);
  });

  testWidgets('hero headline: at most 3 lines at 1440, 4 at 375',
      (tester) async {
    const headline = '5+ years building Flutter apps, live on Google Play, '
        'the App Store and AppGallery.';
    int headlineLines() => tester
        .widgetList<Text>(find.byType(Text))
        .where((t) =>
            (t.style?.fontSize ?? 0) >= 31 &&
            t.data != null &&
            headline.contains(t.data!))
        .length;
    await pumpSite(tester, 1440);
    expect(headlineLines(), inInclusiveRange(1, 3));
    await unmount(tester);
    await pumpSite(tester, 375);
    expect(headlineLines(), inInclusiveRange(1, 4));
    await unmount(tester);
  });

  testWidgets('switching Customer / Partner never shows both texts',
      (tester) async {
    await pumpSite(tester, 1440);
    final customer =
        projects.firstWhere((p) => p.name == 'DeliverIt').description;
    final partner =
        projects.firstWhere((p) => p.name == 'DeliverIt Partner').description;
    final tab = find.text('Partner');
    await tester.ensureVisible(tab);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.tap(tab);
    for (var t = 0; t < 4; t++) {
      await tester.pump(const Duration(milliseconds: 50)); // mid-fade
      expect(find.text(customer), findsNothing);
      expect(find.text(partner), findsOneWidget);
    }
    await unmount(tester);
  });

  // Real key events, not semantics. The web build maps Enter to
  // ButtonActivateIntent instead of ActivateIntent; cover both mappings.
  for (final web in [false, true]) {
    testWidgets(
        'Enter on a focused Tappable taps it'
        '${web ? ' (web key mapping)' : ''}', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        // As on the web: Enter only ever sends ButtonActivateIntent.
        shortcuts: web
            ? {
                ...WidgetsApp.defaultShortcuts,
                const SingleActivator(LogicalKeyboardKey.enter):
                    const ButtonActivateIntent(),
              }
            : null,
        home: Center(
          child: Tappable(
            label: 'Go',
            onTap: () => taps++,
            builder: (context, state) => const SizedBox(width: 40, height: 40),
          ),
        ),
      ));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // focus it
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, 1);
    });
  }

  group('screen gallery', () {
    Finder screen(String app, int n, int of) =>
        find.bySemanticsLabel('$app screen $n of $of');
    Matcher front(bool isFront) => isSemantics(isSelected: isFront);

    /// The device's own focus node, inside the node that carries its label.
    FocusNode nodeOf(WidgetTester tester, Finder f) => find
        .descendant(of: f, matching: find.byType(Focus))
        .evaluate()
        .map((e) => (e.widget as Focus).focusNode)
        .whereType<FocusNode>()
        .firstWhere((n) => n.canRequestFocus);

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    test('desktop set: neighbours overlap at most 24%, evenly', () {
      final l = GalleryLayout.of(maxWidth: 604, count: 4, desktop: true);
      for (var k = 1; k < 4; k++) {
        final a = l.slot(k - 1), b = l.slot(k);
        final overlap = a.x + a.scale - b.x;
        expect(overlap, greaterThan(0));
        expect(overlap / b.scale, lessThanOrEqualTo(0.24));
      }
      expect(l.size.width, lessThanOrEqualTo(604));
    });

    testWidgets('desktop: one baseline; Enter, Space and arrows switch',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSite(tester, 1440);
      final bottoms = [
        for (var n = 1; n <= 3; n++)
          tester.getRect(screen('Gooolak', n, 3)).bottom,
      ];
      expect(bottoms[1], moreOrLessEquals(bottoms[0], epsilon: 0.5));
      expect(bottoms[2], moreOrLessEquals(bottoms[0], epsilon: 0.5));
      expect(tester.getSemantics(screen('Gooolak', 1, 3)), front(true));

      // Enter on a side device brings it to the front.
      nodeOf(tester, screen('Gooolak', 2, 3)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(tester.getSemantics(screen('Gooolak', 2, 3)), front(true));
      expect(tester.getSemantics(screen('Gooolak', 1, 3)), front(false));
      expect(
          tester.getSemantics(
              find.bySemanticsLabel('Show Gooolak screen 2 of 3')),
          front(true));

      // Arrows step, and focus follows the front device.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(tester);
      expect(tester.getSemantics(screen('Gooolak', 3, 3)), front(true));
      expect(FocusManager.instance.primaryFocus,
          nodeOf(tester, screen('Gooolak', 3, 3)));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await settle(tester);
      expect(tester.getSemantics(screen('Gooolak', 1, 3)), front(true));

      // Space works too.
      nodeOf(tester, screen('Gooolak', 3, 3)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      expect(tester.getSemantics(screen('Gooolak', 3, 3)), front(true));

      semantics.dispose();
      await unmount(tester);
    });

    testWidgets('family switch shows the other app\'s set', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSite(tester, 1440);
      expect(screen('DeliverIt', 1, 4), findsOneWidget);
      await tester.ensureVisible(find.text('Partner'));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text('Partner'));
      await settle(tester);
      expect(screen('DeliverIt Partner', 1, 4), findsOneWidget);
      expect(screen('DeliverIt', 1, 4), findsNothing);
      semantics.dispose();
      await unmount(tester);
    });

    for (final width in [360.0, 768.0]) {
      testWidgets('snap row at ${width.toInt()}px: swipe to the next screen',
          (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpSite(tester, width, textScale: 1.3);
        final strip = find.byType(PageView).first;
        await tester.ensureVisible(strip);
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.getSemantics(screen('Gooolak', 1, 3)), front(true));
        await tester.drag(strip, const Offset(-200, 0));
        await settle(tester);
        expect(tester.getSemantics(screen('Gooolak', 2, 3)), front(true));
        expect(
            tester.getSemantics(
                find.bySemanticsLabel('Show Gooolak screen 2 of 3')),
            front(true));
        expect(tester.takeException(), isNull);
        semantics.dispose();
        await unmount(tester);
      });
    }
  });

  group('About', () {
    testWidgets('sits between Work and Craft, and its nav link goes there',
        (tester) async {
      await pumpSite(tester, 1440);
      expect(find.text('About'), findsWidgets);
      expect(find.text(aboutText()), findsOneWidget);
      double top(Type t) => tester.getTopLeft(find.byType(t)).dy;
      expect(top(AboutSection), greaterThan(top(WorkSection)));
      expect(top(CraftSection), greaterThan(top(AboutSection)));

      final controller = tester
          .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .controller!;
      final aboutTop = top(AboutSection) - top(HeroSection);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab); // ... to "About"
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(controller.offset, moreOrLessEquals(aboutTop, epsilon: 1));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    test('employer name follows kShowEmployer', () {
      expect(aboutText(showEmployer: true),
          contains('Nafith Logistics International'));
      expect(aboutText(showEmployer: false), isNot(contains('Nafith')));
      expect(aboutText(showEmployer: false), contains('Since 2022'));
    });
  });

  group('lite mode', () {
    test('turns on only once 60 scrolling frames have a slow p75', () {
      final early = PerfGovernor();
      for (var i = 0; i < 59; i++) {
        early.addSample(30);
      }
      expect(early.lite.value, isFalse, reason: 'window not full yet');

      final g = PerfGovernor();
      for (var i = 0; i < 120; i++) {
        g.addSample(8);
      }
      expect(g.lite.value, isFalse);
      // 46 fast + 14 slow: the 75th percentile is still a fast frame.
      for (var i = 0; i < 14; i++) {
        g.addSample(20);
      }
      expect(g.p75, 8);
      expect(g.lite.value, isFalse);
      // Two more slow frames tip the 75th percentile over budget.
      g.addSample(20);
      g.addSample(20);
      expect(g.lite.value, isTrue);
    });

    test('never flips back once on', () {
      final g = PerfGovernor();
      for (var i = 0; i < 60; i++) {
        g.addSample(25);
      }
      expect(g.lite.value, isTrue);
      var changes = 0;
      g.lite.addListener(() => changes++);
      for (var i = 0; i < 600; i++) {
        g.addSample(4);
      }
      expect(g.lite.value, isTrue);
      expect(changes, 0);
    });

    Future<bool> liteAt(
        WidgetTester tester, double width, PerfGovernor governor) async {
      late bool lite;
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(size: Size(width, 800)),
        child: LiteScope(
          governor: governor,
          child: Builder(builder: (context) {
            lite = LiteMode.of(context);
            return const SizedBox();
          }),
        ),
      ));
      return lite;
    }

    testWidgets('on for phone widths, else only when the governor says',
        (tester) async {
      final g = PerfGovernor();
      expect(await liteAt(tester, 360, g), isTrue);
      expect(await liteAt(tester, 1440, g), isFalse);
      g.lite.value = true;
      expect(await liteAt(tester, 1440, g), isTrue);
    });

    testWidgets('lite devices draw one shadow, normal ones two',
        (tester) async {
      Future<int> shadows(bool lite) async {
        await tester.pumpWidget(LiteMode(
          lite: lite,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: DeviceFrame(width: 200, child: SizedBox()),
            ),
          ),
        ));
        final box = tester.widget<DecoratedBox>(find
            .descendant(
                of: find.byType(DeviceFrame),
                matching: find.byType(DecoratedBox))
            .first);
        return (box.decoration as BoxDecoration).boxShadow!.length;
      }

      expect(await shadows(false), 2);
      expect(await shadows(true), 1);
    });
  });

  testWidgets('precache covers every screenshot drawn, at the same size',
      (tester) async {
    await pumpSite(tester, 1440);
    final requested = ScreenshotPrecache.instance.requested;
    var drawn = 0;
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      final p = image.image;
      final (String, int?) key = switch (p) {
        ResizeImage(imageProvider: AssetImage a, :final height) => (
            a.assetName,
            height
          ),
        AssetImage a => (a.assetName, null),
        _ => ('', null),
      };
      if (!key.$1.startsWith('assets/projects/')) continue;
      drawn++;
      expect(requested, contains(key), reason: '$key is drawn');
    }
    expect(drawn, greaterThan(10));
    await unmount(tester);
  });

  test('bundledAssets completes and lists the screenshots', () async {
    // Prime the manifest cache first, as google_fonts does on the real
    // site: that cached path is the one that used to never complete.
    await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = await bundledAssets().timeout(const Duration(seconds: 2));
    expect(assets, contains('assets/projects/gooolak/1.png'));
  });
}

bool _isDescendant(RenderObject node, RenderObject ancestor) {
  RenderObject? n = node;
  while (n != null) {
    if (identical(n, ancestor)) return true;
    n = n.parent;
  }
  return false;
}
