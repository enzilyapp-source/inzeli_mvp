import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inzeli/api_auth.dart';
import 'package:inzeli/pages/account_phone_verification_page.dart';
import 'package:inzeli/pages/profile_page.dart';
import 'package:inzeli/social_sign_in.dart';
import 'package:inzeli/state.dart';
import 'package:inzeli/widgets/social_sign_in_buttons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Unconfigured provider buttons stay disabled by default', () {
    expect(NativeSocialSignIn.googleAvailable, false);
    expect(NativeSocialSignIn.appleAvailable, false);
  });
  test('Backend error codes survive localization for the signup-details flow',
      () {
    final response = ApiResponse.fromHttp(http.Response(
        jsonEncode({'statusCode': 400, 'message': 'USERNAME_REQUIRED'}), 400));
    expect(response.code, 'USERNAME_REQUIRED');
    expect(response.message, 'اسم المستخدم مطلوب');
  });
  test(
      'New signup sends explicit deadline consent and linking uses the existing authenticated session',
      () async {
    await http.runWithClient(() async {
      final c = SocialCredential('google', 'nonce', 'fixture-provider-token');
      expect(
          (await c.submit(
                  username: 'fixture_user', name: 'Fixture', consent: true))
              .ok,
          true);
      expect((await c.submit(linkToken: 'fixture-existing-session')).ok, true);
    },
        () => MockClient((request) async {
              final body = jsonDecode(request.body);
              expect(body['challengeId'], 'nonce');
              if (request.url.path.endsWith('/link')) {
                expect(request.headers['authorization'],
                    'Bearer fixture-existing-session');
              } else {
                expect(body['acceptPhoneDeadline'], true);
                expect(body['username'], 'fixture_user');
              }
              return http.Response('{"ok":true,"data":{}}', 200);
            }));
  });
  testWidgets('Existing login UI has no unconfigured social buttons',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SocialSignInButtons(onSession: (_) async {}))));
    expect(find.textContaining('Google'), findsNothing);
    expect(find.textContaining('Apple'), findsNothing);
  });
  testWidgets(
      'Phone verification is account-bound and clears the deletion deadline',
      (tester) async {
    await http.runWithClient(() async {
      final app = AppState()
        ..userId = 'fixture'
        ..token = 'fixture-session'
        ..soundMuted = true
        ..phoneVerificationDueAt = DateTime.now().add(const Duration(days: 7));
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  AccountPhoneVerificationPage(app: app))),
                      child: const Text('Verify'))))));
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '+96555512345');
      await tester.tap(find.text('إرسال الرمز'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.tap(find.text('تأكيد الرقم'));
      await tester.pumpAndSettle();
      expect(app.phoneVerifiedAt, isNotNull);
      expect(app.phoneVerificationDueAt, isNull);
      expect(app.userId, 'fixture');
      expect(find.byType(AccountPhoneVerificationPage), findsNothing);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
        () => MockClient((r) async {
              expect(r.headers['authorization'], isNotNull);
              if (r.url.path.endsWith('/phone/request-otp')) {
                return http.Response(
                    '{"ok":true,"data":{"requestId":"otp-fixture"}}', 200);
              }
              if (r.url.path.endsWith('/phone/verify-otp')) {
                expect(jsonDecode(r.body)['requestId'], 'otp-fixture');
                return http.Response(
                    jsonEncode({
                      'ok': true,
                      'data': {
                        'token': 'fixture-session-verified',
                        'user': {
                          'id': 'fixture',
                          'displayName': 'Fixture',
                          'phone': '+96555512345',
                          'phoneVerifiedAt':
                              DateTime.now().toUtc().toIso8601String(),
                          'phoneVerificationDueAt': null,
                          'gamePearls': {'كوت': 5},
                          'gameBadgeProgress': {'كوت': 5}
                        }
                      }
                    }),
                    200,
                    headers: {'content-type': 'application/json'});
              }
              return http.Response('{"ok":true,"data":[]}', 200);
            }));
  });
  testWidgets(
      'Pending profile shows the permanent deletion warning with a verification action',
      (tester) async {
    final app = AppState()
      ..displayName = 'Fixture'
      ..soundMuted = true
      ..phoneVerificationDueAt = DateTime.now().add(const Duration(days: 7));
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: ProfilePage(app: app))));
    await tester.pumpAndSettle();
    expect(find.text('وثّق رقمك خلال مهلة ٧ أيام'), findsOneWidget);
    expect(find.textContaining('حذف الحساب نهائيًا'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}
