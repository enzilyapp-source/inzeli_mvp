import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/state.dart';
import 'package:inzeli/pages/dewanyah_list_page.dart';
import 'package:inzeli/widgets/game_scope_choices.dart';
import 'package:inzeli/widgets/home_game_controls.dart';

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
  for (final config in [(280.0, 1.6), (390.0, 1.0), (840.0, 1.0)]) {
    testWidgets('Dewanyah dashboard fits ${config.$1} with text ${config.$2}',
        (tester) async {
      await http.runWithClient(() async {
        final size = Size(config.$1, 1000);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final app = AppState()
          ..userId = 'fixture-owner'
          ..displayName = 'اختبار'
          ..soundMuted = true;
        await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark().copyWith(
                textTheme:
                    ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: TextScaler.linear(config.$2)),
                child: DewanyahListPage(app: app, embedded: true))));
        await tester.pumpAndSettle();
        expect(find.text('ديوانية الغريب'), findsOneWidget);
        final request = find.text('طلب ديوانية');
        await tester.ensureVisible(request);
        await tester.pumpAndSettle();
        expect(
            find.byWidgetPredicate((w) => w is ScopeChoiceArt && w.slot == 2),
            findsOneWidget);
        await tester.runAsync(() async {
          await precacheImage(
              const ResizeImage(AssetImage(ScopeChoiceArt.asset), width: 1304),
              tester.element(request));
        });
        await tester.pumpAndSettle();
        if (config.$1 == 390) {
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('goldens/dewanyah_dashboard.png'));
        }
        await tester.tap(request);
        await tester.pumpAndSettle();
        expect(find.text('اسم الديوانية'), findsOneWidget);
        await tester.tap(find.byTooltip('إغلاق'));
        await tester.pumpAndSettle();
        final board = find.byKey(const ValueKey('dew-board-toggle'));
        await tester.ensureVisible(board);
        await tester.pumpAndSettle();
        await tester.tap(board);
        await tester.pumpAndSettle();
        expect(find.text('إخفاء ترتيب الديوانيات'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
          () => MockClient((request) async {
                expect(request.method,
                    'GET'); // Presentation must never mutate live data.
                final data = request.url.path.endsWith('/dewanyah')
                    ? [
                        {
                          'id': 'fixture-dew',
                          'name': 'ديوانية الغريب',
                          'ownerUserId': 'fixture-owner',
                          'games': [
                            {'gameId': 'كوت'}
                          ],
                          'status': 'live'
                        }
                      ]
                    : [];
                return http.Response(
                    jsonEncode({'ok': true, 'data': data}), 200,
                    headers: {'content-type': 'application/json'});
              }));
    });
  }
  for (final direction in [TextDirection.rtl, TextDirection.ltr]) {
    testWidgets('Room action uses explicit $direction over inherited direction',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Directionality(
                  textDirection: TextDirection.ltr,
                  child: RoomActionCard(
                      textDirection: direction,
                      title: 'شرّف',
                      subtitle: 'امسح QR',
                      icon: Icons.qr_code_scanner,
                      onTap: () {})))));
      final title = find.text('شرّف');
      expect(Directionality.of(tester.element(title)), direction);
      final titleRect = tester.getRect(title);
      final iconRect = tester.getRect(find.byIcon(Icons.qr_code_scanner));
      expect(
          direction == TextDirection.rtl
              ? titleRect.right < iconRect.left
              : titleRect.left > iconRect.right,
          true);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
