import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/pages/player_profile_page.dart';
import 'package:inzeli/state.dart';
import 'package:inzeli/widgets/rank_identity.dart';
import 'package:inzeli/widgets/reward_avatar_frame.dart';

Map<String, dynamic> remote(
        {String id = 'target',
        String? frame = 'reward_heritage_falcon',
        String? banner = 'reward_banner_good'}) =>
    {
      'userId': id,
      'displayName': 'ABDULLAH_AZ',
      'publicId': 'f7fjp2',
      'themeId': frame,
      'frameId': null,
      'cardId': banner,
      'avatarBase64': null,
      'avatarPath': null,
      'wins': 64,
      'losses': 43,
      'gamePearls': {'جاكارو': 10, 'كوت': 5},
      'gameBadgeProgress': {'جاكارو': 10, 'كوت': 5},
      'playedGames': ['جاكارو'],
      'gameStats': {
        'جاكارو': {'wins': 64, 'losses': 43}
      },
    };
http.Response response(Map<String, dynamic> data) =>
    http.Response(jsonEncode({'ok': true, 'data': data}), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
AppState viewer() => AppState()
  ..userId = 'viewer'
  ..displayName = 'Viewer'
  ..themeId = 'reward_tier_best'
  ..cardId = 'reward_banner_best'
  ..soundMuted = true
  ..gamePearls = {'شطرنج': 30}
  ..gameBadgeProgress = {'شطرنج': 30};
Widget page(
        AppState app,
        {String? id = 'target',
        double scale = 1}) =>
    MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark().copyWith(
            textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Tajawal')),
        home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: PlayerProfilePage(
                app: app, userId: id, playerName: 'ABDULLAH_AZ')));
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
    testWidgets(
        'Public profile loads the viewed frame/banner at width ${config.$1}',
        (tester) async {
      await http.runWithClient(() async {
        tester.view.physicalSize = Size(config.$1, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final app = viewer();
        app.userProfiles['target'] = {
          'id': 'target',
          'themeId': null,
          'displayName': 'ABDULLAH_AZ'
        };
        await tester.pumpWidget(page(app, scale: config.$2));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<RewardAvatarFrame>(find.byType(RewardAvatarFrame))
                .slot,
            23);
        final banner = tester.widget<CustomPaint>(
            find.byKey(const ValueKey('public-player-banner')));
        expect((banner.painter as RankBannerPainter).rank.key, 'good');
        final hero = find.byKey(const ValueKey('public-player-hero'));
        final medals = tester.widgetList<RankMedal>(
            find.descendant(of: hero, matching: find.byType(RankMedal)));
        expect(medals.every((m) => m.threshold == 10), true);
        expect(find.text('64'), findsOneWidget);
        expect(find.text('43'), findsOneWidget);
        expect(app.themeId, 'reward_tier_best');
        expect(app.cardId, 'reward_banner_best');
        expect(tester.takeException(), isNull);
        if (config.$1 == 390) {
          await tester.runAsync(() async {
            await precacheImage(
                const ResizeImage(
                    AssetImage('lib/assets/rewards/heritage_frames_v1.png'),
                    width: 1620),
                tester.element(hero));
          });
          await tester.pumpAndSettle();
          await expectLater(find.byType(MaterialApp),
              matchesGoldenFile('goldens/public_player_appearance.png'));
        }
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
          () => MockClient((r) async {
                expect(r.method, 'GET');
                expect(r.url.path.endsWith('/users/target/stats'), true);
                return response(remote());
              }));
    });
  }
  testWidgets('Fresh explicit null removes cached cosmetics', (tester) async {
    await http.runWithClient(() async {
      final app = viewer();
      app.userProfiles['target'] = {
        'id': 'target',
        'themeId': 'reward_tier_best',
        'cardId': 'reward_banner_best'
      };
      await tester.pumpWidget(page(app));
      await tester.pumpAndSettle();
      expect(find.byType(RewardAvatarFrame), findsNothing);
      expect(find.byKey(const ValueKey('public-player-banner')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
        () => MockClient(
            (r) async => response(remote(frame: null, banner: null))));
  });
  testWidgets('Offline lookup retains matching legacy cached cosmetics',
      (tester) async {
    await http.runWithClient(() async {
      final app = viewer();
      app.userProfiles['ABDULLAH_AZ'] = {
        'id': 'target',
        'themeId': 'reward_tier_good',
        'cardId': 'reward_banner_good'
      };
      await tester.pumpWidget(page(app));
      await tester.pumpAndSettle();
      expect(
          tester.widget<RewardAvatarFrame>(find.byType(RewardAvatarFrame)).slot,
          2);
      expect(
          find.byKey(const ValueKey('public-player-banner')), findsOneWidget);
      expect(find.text('شطرنج'),
          findsNothing); // Never show the viewer's progress.
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    }, () => MockClient((r) async => http.Response('{}', 503)));
  });
  testWidgets(
      'Namesakes and late profile responses cannot replace the viewed identity',
      (tester) async {
    final first = Completer<http.Response>();
    await http.runWithClient(() async {
      final app = viewer();
      app.userProfiles['ABDULLAH_AZ'] = {
        'id': 'wrong-player',
        'themeId': 'reward_tier_best',
        'cardId': 'reward_banner_best'
      };
      await tester.pumpWidget(page(app));
      await tester.pump();
      expect(find.byType(RewardAvatarFrame), findsNothing);
      await tester.pumpWidget(page(app, id: 'second'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<RewardAvatarFrame>(find.byType(RewardAvatarFrame)).slot,
          2);
      first.complete(response(
          remote(frame: 'reward_tier_best', banner: 'reward_banner_best')));
      await tester.pumpAndSettle();
      expect(
          tester.widget<RewardAvatarFrame>(find.byType(RewardAvatarFrame)).slot,
          2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
        () => MockClient((r) async => r.url.path.contains('/target/')
            ? await first.future
            : response(remote(id: 'second', frame: 'reward_tier_good'))));
  });
}
