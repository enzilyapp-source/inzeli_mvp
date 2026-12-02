import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui' show DisplayFeature, DisplayFeatureType, DisplayFeatureState;
import 'package:inzeli/widgets/adaptive_game_frame.dart';
import 'package:inzeli/pages/games_page.dart';
import 'package:inzeli/widgets/game_scope_choices.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/main.dart';
import 'package:inzeli/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await (FontLoader('Tajawal')
          ..addFont(rootBundle.load('lib/assets/Tajawal/Tajawal-Regular.ttf')))
        .load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final size in [
      const Size(280, 600),
      const Size(320, 640),
      const Size(720, 740),
      const Size(844, 390),
      const Size(1200, 800)
    ]) {
      testWidgets('Home tabs fit $platform $size with large text',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final app = AppState()
          ..displayName = 'لاعب إنزلي باسم طويل للاختبار'
          ..publicId = 'test-public-id'
          ..tutorialSeen = true
          ..soundMuted = true;
        await tester.pumpWidget(MaterialApp(
            theme: ThemeData.dark().copyWith(
                platform: platform,
                textTheme:
                    ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: const TextScaler.linear(1.6)),
                child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: FoldAwareApp(child: HomePage(app: app))))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
            tester
                .getRect(find.byKey(const ValueKey('home-tab-content')))
                .height,
            greaterThan(150));
        for (final label in [
          'الألعاب',
          'دواوين',
          'سبونسرات',
          'ملفي',
          'الرئيسية'
        ]) {
          // Find destination by semantics as unselected labels may be hidden.
          final index = ['الرئيسية', 'الألعاب', 'دواوين', 'سبونسرات', 'ملفي']
              .indexOf(label);
          await tester.tap(find
              .descendant(
                  of: find.byType(NavigationBar),
                  matching: find.byType(NavigationDestination))
              .at(index));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: label);
        }
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      });
    }
  }
  for (final horizontal in [false, true]) {
    testWidgets(
        'Home keeps all tabs outside ${horizontal ? 'horizontal' : 'vertical'} hinge',
        (tester) async {
      final size = horizontal ? const Size(820, 620) : const Size(820, 800);
      final hinge = horizontal
          ? const Rect.fromLTWH(0, 300, 820, 20)
          : const Rect.fromLTWH(400, 0, 20, 800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppState()
        ..tutorialSeen = true
        ..displayName = 'لاعب تجريبي';
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.dark().copyWith(
              colorScheme: const ColorScheme.dark(
                  primary: Color(0xFFE49A2C), surface: Color(0xFF1C273B)),
              cardTheme: const CardThemeData(color: Color(0xFF1C3249)),
              navigationBarTheme: const NavigationBarThemeData(
                  backgroundColor: Color(0xFF1C273B),
                  indicatorColor: Color(0xFF3F6F82)),
              textTheme:
                  ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
          home: MediaQuery(
              data: MediaQueryData(size: size, displayFeatures: [
                DisplayFeature(
                    bounds: hinge,
                    type: DisplayFeatureType.hinge,
                    state: DisplayFeatureState.postureHalfOpened)
              ]),
              child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: FoldAwareApp(child: HomePage(app: app))))));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(NavigationBar)).overlaps(hinge), false);
      expect(
          tester
              .getRect(find.byKey(const ValueKey('home-tab-content')))
              .overlaps(hinge),
          false);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
  testWidgets('Folding preserves selected tab, game and GamesPage state',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final app = AppState()
      ..tutorialSeen = true
      ..selectedCategory = 'جنجفة'
      ..selectedGame = 'كوت';
    Widget host(Size size) => MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
            data: MediaQueryData(size: size),
            child: Directionality(
                textDirection: TextDirection.rtl,
                child: FoldAwareApp(child: HomePage(app: app)))));
    tester.view.physicalSize = const Size(720, 800);
    await tester.pumpWidget(host(const Size(720, 800)));
    await tester.pumpAndSettle();
    await tester.tap(find
        .descendant(
            of: find.byType(NavigationBar),
            matching: find.byType(NavigationDestination))
        .at(1));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(GamesPage));
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpWidget(host(const Size(320, 640)));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(GamesPage)), same(state));
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1);
    expect(app.selectedGame, 'كوت');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
  for (final width in [280.0, 390.0, 720.0]) {
    testWidgets('Home category opens matching game picker at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppState()
        ..tutorialSeen = true
        ..displayName = 'اختبار'
        ..soundMuted = true;
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData.dark(),
          home: Directionality(
              textDirection: TextDirection.rtl, child: HomePage(app: app))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-create-room')));
      await tester.pumpAndSettle();
      final category = find.byKey(const ValueKey('category-جنجفة'));
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(find.text('كوت'), findsOneWidget);
      expect(find.text('بلوت'), findsOneWidget);
      expect(app.roomCode, isNull);
      final sports = find.byKey(const ValueKey('category-رياضة'));
      await tester.tap(sports);
      await tester.pumpAndSettle();
      expect(find.text('قدم'), findsOneWidget);
      expect(find.text('كوت'), findsNothing);
      final next = find.text('كمل واختار النوع');
      await tester.scrollUntilVisible(next, 250,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.byType(GameScopeChoices), findsOneWidget);
      expect(app.roomCode, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }

  for (final size in [
    const Size(390, 1000),
    const Size(720, 740),
    const Size(844, 390)
  ]) {
    testWidgets('Adaptive home visual preview $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppState()
        ..tutorialSeen = true
        ..displayName = 'لاعب إنزلي';
      await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
              colorScheme: const ColorScheme.dark(
                  primary: Color(0xFFE49A2C), surface: Color(0xFF1C273B)),
              cardTheme: const CardThemeData(color: Color(0xFF1C3249)),
              navigationBarTheme: const NavigationBarThemeData(
                  backgroundColor: Color(0xFF1C273B),
                  indicatorColor: Color(0xFF3F6F82)),
              textTheme:
                  ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
          home: MediaQuery(
              data: MediaQueryData(size: size),
              child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: HomePage(app: app)))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
              'goldens/home_${size.width.toInt()}x${size.height.toInt()}.png'));
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
}
