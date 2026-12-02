import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inzeli/pages/signin_page.dart';
import 'package:inzeli/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> startSignup(WidgetTester tester, AppState app) async {
  tester.view.physicalSize = const Size(480, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.view.resetPhysicalSize());
  await tester.pumpWidget(MaterialApp(home: SignInPage(app: app)));
  await tapVisible(tester, find.textContaining('ما عندك حساب؟'));
  final fields = find.byType(TextFormField);
  for (final entry in [
    'fixture@example.invalid',
    'fixture-password',
    'fixture_user',
    'لاعب تجريبي',
    '55512345'
  ].asMap().entries) {
    await tester.ensureVisible(fields.at(entry.key));
    await tester.enterText(fields.at(entry.key), entry.value);
  }
  await tapVisible(
      tester,
      find
          .ancestor(
              of: find.text('تاريخ الميلاد'), matching: find.byType(InkWell))
          .first);
  await tapVisible(tester, find.text('تم'));
  await tapVisible(tester, find.text('إرسال رمز التحقق'));
  expect(find.byKey(const ValueKey('signup-edit-details')), findsOneWidget);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
      'Correcting a phone preserves the draft and verifies only the new challenge',
      (tester) async {
    final app = AppState()..soundMuted = true;
    final requests = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await startSignup(tester, app);
      await tester.ensureVisible(find.byType(TextFormField).last);
      await tester.enterText(find.byType(TextFormField).last, '111111');
      await tapVisible(
          tester, find.byKey(const ValueKey('signup-edit-details')));
      expect(find.text('رمز التحقق (OTP)'), findsNothing);
      final fields =
          tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();
      expect(fields.map((field) => field.controller!.text), [
        'fixture@example.invalid',
        'fixture-password',
        'fixture_user',
        'لاعب تجريبي',
        '55512345'
      ]);
      expect(
          tester
              .widgetList<TextField>(find.byType(TextField))
              .every((field) => !field.readOnly),
          true);
      final phone = find.byType(TextFormField).last;
      await tester.ensureVisible(phone);
      await tester.enterText(phone, '55598765');
      await tapVisible(tester, find.text('إرسال رمز التحقق'));
      expect(
          tester
              .widget<TextFormField>(find.byType(TextFormField).last)
              .controller!
              .text,
          isEmpty);
      await tester.ensureVisible(find.byType(TextFormField).last);
      await tester.enterText(find.byType(TextFormField).last, '222222');
      await tapVisible(tester, find.text('تأكيد الرمز'));
      expect(requests[0]['phone'], '+96555512345');
      expect(requests[1]['phone'], '+96555598765');
      expect(requests[1]['birthDate'], requests[0]['birthDate']);
      expect(requests[2], {'requestId': 'challenge-2', 'code': '222222'});
      expect(app.token, isNull);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              requests.add(Map<String, dynamic>.from(jsonDecode(request.body)));
              if (request.url.path.endsWith('/verify-otp')) {
                return http.Response(
                    '{"ok":false,"code":"OTP_INVALID","message":"OTP_INVALID"}',
                    400);
              }
              return http.Response(
                  jsonEncode({
                    'ok': true,
                    'data': {
                      'otpRequired': true,
                      'requestId': 'challenge-${requests.length}',
                      'deliveryChannel': 'sms'
                    }
                  }),
                  200);
            }));
    app.dispose();
  });

  testWidgets('An in-flight verification cannot switch the signup identity',
      (tester) async {
    final app = AppState()..soundMuted = true;
    final verification = Completer<http.Response>();
    await http.runWithClient(() async {
      await startSignup(tester, app);
      final otp = find.byType(TextFormField).last;
      await tester.ensureVisible(otp);
      await tester.enterText(otp, '123456');
      await tester.ensureVisible(find.text('تأكيد الرمز'));
      await tester.tap(find.text('تأكيد الرمز'));
      await tester.pump();
      expect(
          tester
              .widget<TextButton>(
                  find.byKey(const ValueKey('signup-edit-details')))
              .onPressed,
          isNull);
      expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('signup-back')))
              .onPressed,
          isNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byKey(const ValueKey('signup-edit-details')), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField).first).readOnly,
          true);
      verification.complete(http.Response(
          '{"ok":false,"code":"OTP_INVALID","message":"OTP_INVALID"}', 400));
      await tester.pumpAndSettle();
      await tapVisible(
          tester, find.byKey(const ValueKey('signup-edit-details')));
      expect(find.text('رمز التحقق (OTP)'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/verify-otp')) {
                return verification.future;
              }
              return http.Response(
                  '{"ok":true,"data":{"otpRequired":true,"requestId":"fixture-challenge","deliveryChannel":"sms"}}',
                  200);
            }));
    app.dispose();
  });

  for (final systemBack in [false, true]) {
    testWidgets(
        '${systemBack ? 'System' : 'Header'} back returns from OTP to the populated signup form',
        (tester) async {
      final app = AppState()..soundMuted = true;
      var calls = 0;
      await http.runWithClient(() async {
        await startSignup(tester, app);
        if (systemBack) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await tester.tap(find.byKey(const ValueKey('signup-back')));
          await tester.pumpAndSettle();
        }
        expect(find.text('رمز التحقق (OTP)'), findsNothing);
        expect(find.text('تسجيل حساب'), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField).last).readOnly,
            false);
        expect(
            tester
                .widget<TextFormField>(find.byType(TextFormField).last)
                .controller!
                .text,
            '55512345');
        expect(calls, 1,
            reason: 'Going back must not send an OTP or create an account');
        await tester.tap(find.byKey(const ValueKey('signup-back')));
        await tester.pumpAndSettle();
        expect(find.text('تسجيل دخول'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
          () => MockClient((_) async {
                calls++;
                return http.Response(
                    '{"ok":true,"data":{"otpRequired":true,"requestId":"fixture-challenge","deliveryChannel":"sms"}}',
                    200);
              }));
      app.dispose();
    });
  }
}
