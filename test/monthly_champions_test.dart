import 'dart:async';
import 'package:inzeli/main.dart' show HomePage;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/state.dart';
import 'package:inzeli/widgets/monthly_champions.dart';
import 'package:inzeli/widgets/reward_avatar_frame.dart';
import 'package:inzeli/pages/player_profile_page.dart';
import 'package:inzeli/pages/account_settings_page.dart';
import 'package:inzeli/pages/profile_page.dart';
import 'package:inzeli/widgets/gold_app_icon.dart';

http.Response reply(Object data) =>
    http.Response(jsonEncode({'ok': true, 'data': data}), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    for (final channel in [
      'OneSignal#debug',
      'OneSignal',
      'OneSignal#user',
      'OneSignal#pushsubscription',
      'OneSignal#notifications'
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
  });
  test('Completed month uses Kuwait boundary including January rollover', () {
    expect(lastCompletedMonth(DateTime.utc(2026, 11, 30, 20, 59)),
        DateTime(2026, 10));
    expect(
        lastCompletedMonth(DateTime.utc(2026, 11, 30, 21)), DateTime(2026, 11));
    expect(lastCompletedMonth(DateTime.utc(2027, 1, 2)), DateTime(2026, 12));
  });
  test(
      'Monthly reset protects 17 but only 5 can be spent; older responses do not erase earned rank',
      () async {
    final app = AppState()
      ..userId = 'u'
      ..pearlsResetMonth = '2000-01'
      ..gamePearls = {'كوت': 17, 'بلوت': 9}
      ..gameBadgeProgress = {'كوت': 17, 'بلوت': 9};
    expect(app.pearlsForGame('كوت'), 5);
    expect(app.displayPearlsForGame('كوت'), 17);
    expect(app.displayPearlsForGame('بلوت'), 5);
    await app.applyAchievementSnapshot({
      'userId': 'u',
      'gamePearls': {'كوت': 5},
      'gameBadgeProgress': {'كوت': 5}
    });
    expect(app.displayPearlsForGame('كوت'), 17);
    await app.applyAchievementSnapshot({
      'userId': 'another-player',
      'gamePearls': {'كوت': 99},
      'gameBadgeProgress': {'كوت': 99}
    });
    expect(app.displayPearlsForGame('كوت'), 17);
    app.gamePearls['كوت'] = 18;
    expect(app.displayPearlsForGame('كوت'), 18);
    await app.clearAuth();
    expect(app.gameBadgeProgress, isEmpty);
    app.dispose();
  });
  for (final config in [(280.0, 1.6), (390.0, 1.0), (840.0, 1.0)]) {
    testWidgets(
        'Monthly podium navigation, frames and hidden categories at ${config.$1}',
        (tester) async {
      await http.runWithClient(() async {
        tester.view.physicalSize = Size(config.$1, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final app = AppState()..soundMuted = true;
        app.applyHiddenGames(app.games.values
            .expand((g) => g)
            .where((g) => g != 'كوت')
            .toList());
        expect(app.mainGames.keys, ['جنجفة']);
        await tester.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark().copyWith(
                textTheme:
                    ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
            home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(config.$2)),
                child: Scaffold(
                    body: SingleChildScrollView(
                        child: MonthlyChampions(app: app))))));
        await tester.pumpAndSettle();
        expect(find.text('أبطال الشهر'), findsOneWidget);
        expect(find.byType(RewardAvatarFrame), findsWidgets);
        expect(
            tester
                .widget<IconButton>(
                    find.byKey(const ValueKey('champions-newer')))
                .onPressed,
            isNull);
        if (config.$1 == 390) {
          await tester.runAsync(() => precacheImage(
              const ResizeImage(
                  AssetImage('lib/assets/rewards/avatar_frames_v1.png'),
                  width: 1620),
              tester.element(find.byType(MonthlyChampions))));
          await tester.pumpAndSettle();
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('goldens/monthly_champions.png'));
        }
        await tester.tap(find.byKey(const ValueKey('champions-older')));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<IconButton>(
                    find.byKey(const ValueKey('champions-newer')))
                .onPressed,
            isNotNull);
        await tester.tap(find.byKey(const ValueKey('champion-1')));
        await tester.pumpAndSettle();
        expect(find.byType(PlayerProfilePage), findsOneWidget);
        expect(
            tester
                .widget<PlayerProfilePage>(find.byType(PlayerProfilePage))
                .userId,
            'winner-1');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
          () => MockClient((r) async {
                expect(r.method, 'GET');
                if (r.url.path.contains('/users/')) {
                  return http.Response('{}', 503);
                }
                expect(r.url.queryParameters['gameId'], 'كوت');
                return reply({
                  'rows': [
                    for (var i = 1; i <= 5; i++)
                      {
                        'rank': i,
                        'userId': 'winner-$i',
                        'displayName': [
                          'سالم',
                          'نورة',
                          'فهد',
                          'راشد',
                          'مها'
                        ][i - 1],
                        'themeId': 'reward_tier_good',
                        'playedCount': 15 - i,
                        'wins': 12 - i,
                        'losses': 2,
                        'pearls': 20 - i
                      }
                  ]
                });
              }));
    });
    testWidgets('Settings fit ${config.$1} and persist mute/privacy controls',
        (tester) async {
      tester.view.physicalSize = Size(config.$1, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppState()
        ..displayName = 'MariamA'
        ..email = 'test@local.invalid'
        ..soundMuted = false;
      await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
              textTheme:
                  ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
          home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(config.$2)),
              child: AccountSettingsPage(
                  app: app,
                  onAccount: () {},
                  onAvatar: () {},
                  onDelete: () {}))));
      await tester.pumpAndSettle();
      await tester.runAsync(() => precacheImage(
          const ResizeImage(AssetImage('lib/assets/ui/gold_icons.png'),
              width: 1774),
          tester.element(find.byType(GoldAppIcon))));
      await tester.pumpAndSettle();
      if (config.$1 == 390) {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/account_settings.png'));
      }
      final mute = find.text('كتم الصوت');
      await tester.scrollUntilVisible(mute, 180,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(mute);
      await tester.pumpAndSettle();
      expect(app.soundMuted, true);
      final privacy = find.text('إخفاء الملف الشخصي');
      await tester.scrollUntilVisible(privacy, 180,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(privacy);
      await tester.pumpAndSettle();
      expect(app.profilePrivate, true);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
  testWidgets(
      'Old-month replies cannot replace the selected month; empty history stays empty',
      (tester) async {
    final first = Completer<http.Response>();
    var calls = 0;
    await http.runWithClient(() async {
      final app = AppState()..soundMuted = true;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(child: MonthlyChampions(app: app)))));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('champions-older')));
      await tester.pumpAndSettle();
      first.complete(reply({
        'rows': [
          {
            'rank': 1,
            'userId': 'stale',
            'displayName': 'Stale',
            'wins': 1,
            'losses': 0,
            'playedCount': 1
          }
        ]
      }));
      await tester.pumpAndSettle();
      expect(find.text('Stale'), findsNothing);
      expect(find.text('لا توجد نتائج محفوظة لهذا الشهر'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
        () => MockClient((_) async {
              calls++;
              return calls == 1 ? await first.future : reply({'rows': []});
            }));
  });
  testWidgets('Full monthly home preview uses the existing earned player card',
      (tester) async {
    await http.runWithClient(() async {
      tester.view.physicalSize = const Size(390, 1350);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.now().toUtc().add(const Duration(hours: 3));
      final app = AppState()
        ..tutorialSeen = true
        ..displayName = 'MariamA'
        ..publicId = '9xb39t'
        ..soundMuted = true
        ..themeId = 'reward_tier_beginner'
        ..cardId = 'reward_banner_beginner'
        ..playedGameIds = {'كوت'}
        ..pearlsResetMonth =
            '${now.year}-${now.month.toString().padLeft(2, '0')}'
        ..gamePearls = {'كوت': 5}
        ..gameBadgeProgress = {'كوت': 17};
      await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark().copyWith(
              textTheme:
                  ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
          home: HomePage(app: app)));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final context = tester.element(find.byType(MonthlyChampions));
        await precacheImage(
            const ResizeImage(
                AssetImage('lib/assets/rewards/avatar_frames_v1.png'),
                width: 1620),
            context);
        await precacheImage(
            const ResizeImage(AssetImage('lib/assets/ui/gold_icons.png'),
                width: 1774),
            context);
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/home_monthly_champions.png'));
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
        () => MockClient((r) async => reply(r.url.path.endsWith('/monthly')
            ? {
                'rows': [
                  for (var i = 1; i <= 5; i++)
                    {
                      'rank': i,
                      'userId': 'preview-$i',
                      'displayName': [
                        'سالم',
                        'نورة',
                        'فهد',
                        'راشد',
                        'مها'
                      ][i - 1],
                      'themeId': i == 1
                          ? 'reward_tier_professional'
                          : 'reward_tier_good',
                      'wins': 13 - i,
                      'losses': 2,
                      'playedCount': 15 - i,
                      'pearls': 20 - i
                    }
                ]
              }
            : [])));
  });
  testWidgets('Only the top settings entry remains in my profile',
      (tester) async {
    final app = AppState()..soundMuted = true;
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: ProfilePage(app: app))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('الإعدادات'), findsOneWidget);
    expect(find.text('الإعدادات'), findsNothing);
    expect(find.text('الملف الشخصي'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}
