import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/state.dart';
import 'package:inzeli/pages/games_page.dart';
import 'package:inzeli/widgets/game_scope_choices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Tajawal')
          ..addFont(rootBundle.load('lib/assets/Tajawal/Tajawal-Regular.ttf')))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final config in [(280.0, 1.6), (390.0, 1.0), (844.0, 1.6)]) {
    testWidgets('Scope choices fit width ${config.$1} and text ${config.$2}',
        (tester) async {
      final size = Size(config.$1, 900);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppState();
      var general = 0;
      var sponsor = 0;
      var dew = 0;
      Widget host(bool enabled) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
              textTheme:
                  ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
          home: MediaQuery(
              data: MediaQueryData(
                  size: size, textScaler: TextScaler.linear(config.$2)),
              child: Scaffold(
                  backgroundColor: const Color(0xFF0C2035),
                  body: SafeArea(
                      child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                        GameScopeChoices(
                            app: app,
                            gameLabel: 'كوت',
                            dewanyahEnabled: enabled,
                            onGeneral: () => general++,
                            onSponsor: () => sponsor++,
                            onDewanyah: () => dew++)
                      ])))));
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await precacheImage(
            const ResizeImage(AssetImage(ScopeChoiceArt.asset), width: 1304),
            tester.element(find.byType(GameScopeChoices)));
      });
      await tester.pumpAndSettle();
      expect(find.text('اختر نوع القيم'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (config.$1 == 390) {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/game_scope_choices.png'));
      }
      for (final id in ['scope-general', 'scope-sponsor', 'scope-dewanyah']) {
        final item = find.byKey(ValueKey(id));
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
      }
      expect([general, sponsor, dew], [1, 1, 1]);
      await tester.pumpWidget(host(false));
      await tester.pumpAndSettle();
      final disabled = find.byKey(const ValueKey('scope-dewanyah'));
      await tester.ensureVisible(disabled);
      await tester.tap(disabled);
      await tester.pumpAndSettle();
      expect(dew, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
  testWidgets('Games start and join actions precede the categories',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = AppState()
      ..selectedCategory = 'جنجفة'
      ..selectedGame = 'كوت';
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
            body: Directionality(
                textDirection: TextDirection.rtl,
                child: GamesPage(app: app, embedded: true)))));
    await tester.pumpAndSettle();
    final start = tester.getRect(find.byKey(const ValueKey('games-start')));
    final join = tester.getRect(find.byKey(const ValueKey('games-join')));
    final category =
        tester.getRect(find.byKey(const ValueKey('category-جنجفة')));
    expect(start.bottom, lessThan(join.top));
    expect(join.bottom, lessThan(category.top));
    expect(find.text('إنزلي'), findsOneWidget);
    expect(find.text('إنشاء غرفة'), findsNothing);
    expect(app.selectedGame, 'كوت');
    expect(app.roomCode, isNull);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}
