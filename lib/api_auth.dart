import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_base.dart';

class ApiResponse<T> {
  final bool ok;
  final String message;
  final T? data;
  final String? code;

  ApiResponse({
    required this.ok,
    required this.message,
    this.data,
    this.code,
  });

  static ApiResponse<Map<String, dynamic>> fromHttp(http.Response res) {
    try {
      final m = jsonDecode(res.body) as Map<String, dynamic>;
      final rawCode = m['code'] ??
          (m['message'] is String &&
                  RegExp(r'^[A-Z][A-Z0-9_]+$').hasMatch(m['message'])
              ? m['message']
              : null);
      final code = (rawCode as String?)?.trim();
      final rawMessage = (m['message'] ?? 'No message').toString();
      return ApiResponse(
        ok: m['ok'] == true,
        message: _friendlyAuthMessage(rawMessage, code),
        data: m['data'] as Map<String, dynamic>?,
        code: code,
      );
    } catch (_) {
      return ApiResponse(
        ok: false,
        message: 'Bad server response (${res.statusCode})',
      );
    }
  }
}

String _friendlyAuthMessage(String message, String? code) {
  final key = (code?.isNotEmpty ?? false) ? code! : message;
  switch (key) {
    case 'SOCIAL_CONFIG_MISSING':
      return 'الدخول بقوقل وأبل غير مفعّل حاليًا';
    case 'SOCIAL_TOKEN_INVALID':
      return 'تعذر التحقق من تسجيل الدخول. حاول مرة أخرى';
    case 'SOCIAL_CHALLENGE_EXPIRED':
      return 'انتهت محاولة الدخول. ابدأ من جديد';
    case 'ACCOUNT_EXPIRED':
      return 'انتهت مهلة توثيق الرقم. الحساب بانتظار الحذف النهائي';
    case 'ACCOUNT_LINK_REQUIRED':
      return 'ادخل إلى حسابك القديم أولًا ثم اربط طريقة الدخول من الإعدادات';
    case 'IDENTITY_IN_USE':
      return 'طريقة الدخول مرتبطة بحساب آخر';
    case 'USERNAME_REQUIRED':
      return 'اسم المستخدم مطلوب';
    case 'USERNAME_INVALID':
      return 'اسم المستخدم يبدأ بحرف إنجليزي ويحتوي ٣–٢٠ حرفًا أو رقمًا أو _';
    case 'USERNAME_RESERVED':
      return 'هذا الاسم مخصص للتطبيق، اختَر اسمًا آخر';
    case 'USERNAME_TAKEN':
      return 'اسم المستخدم محجوز، اختَر اسمًا آخر';
    case 'EMAIL_EXISTS':
      return 'هذا الإيميل مستخدم من قبل';
    case 'PHONE_EXISTS':
      return 'رقم الجوال مستخدم من قبل';
    case 'PHONE_REQUIRED':
      return 'رقم الجوال مطلوب';
    case 'INVALID_PHONE':
      return 'رقم الجوال غير صحيح';
    case 'OTP_RATE_LIMIT':
      return 'تم إرسال رمز قبل لحظات، حاول بعد قليل';
    case 'OTP_PROVIDER_NOT_CONFIGURED':
      return 'خدمة رسائل OTP غير مفعلة على الخادم';
    case 'OTP_VERIFY_NOT_CONFIGURED':
      return 'خدمة التحقق بالمكالمة أو الرسالة غير مفعلة على الخادم';
    case 'OTP_EMAIL_NOT_CONFIGURED':
      return 'خدمة إرسال رمز التحقق بالإيميل غير مفعلة على الخادم';
    case 'OTP_EMAIL_SEND_FAILED':
      return 'تعذر إرسال رمز التحقق بالإيميل، جرّب الرسالة النصية';
    case 'OTP_CALL_SEND_FAILED':
      return 'تعذر إرسال رمز التحقق بالمكالمة، جرّب الرسالة النصية';
    case 'OTP_SEND_FAILED':
      return 'تعذّر إرسال رمز التحقق، حاول مرة أخرى';
    case 'PASSWORD_RESET_NOT_FOUND':
      return 'ما لقينا حساب بهذا الإيميل';
    case 'PASSWORD_RESET_PHONE_MISSING':
      return 'هذا الحساب ما عنده رقم جوال موثق لاسترجاع كلمة السر';
    case 'PASSWORD_RESET_PAYLOAD_INVALID':
      return 'طلب استرجاع كلمة السر غير صالح، أعد المحاولة';
    case 'OTP_NOT_FOUND':
      return 'طلب التحقق غير موجود أو منتهي';
    case 'OTP_INVALID':
      return 'رمز التحقق غير صحيح';
    case 'OTP_EXPIRED':
      return 'رمز التحقق منتهي الصلاحية';
    case 'OTP_TOO_MANY_ATTEMPTS':
      return 'تم تجاوز عدد المحاولات، أعد إرسال الرمز';
    case 'OTP_ALREADY_USED':
      return 'هذا الرمز تم استخدامه مسبقًا';
    case 'PHONE_NOT_VERIFIED':
      return 'رقم الجوال غير موثّق';
    case 'INVALID_CREDENTIALS':
      return 'بيانات الدخول غير صحيحة';
    default:
      return message;
  }
}

Future<ApiResponse<Map<String, dynamic>>> _post(
  String path,
  Map<String, dynamic> body,
) async {
  try {
    final res = await http
        .post(
          Uri.parse('$apiBase$path'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 18));

    // Never log session tokens returned by authentication endpoints.
    if (res.statusCode == 404 && path.contains('/v2/')) {
      return ApiResponse(
          ok: false,
          code: 'SERVER_UPDATE_REQUIRED',
          message:
              'إنشاء الحساب باسم مستخدم يحتاج تحديث الخادم. حاول بعد اكتمال التحديث.');
    }
    return ApiResponse.fromHttp(res);
  } catch (e) {
    final raw = e.toString();
    final lower = raw.toLowerCase();
    final looksLikeNetwork = lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('failed host lookup') ||
        lower.contains('timeout') ||
        lower.contains('handshake');
    final msg = looksLikeNetwork
        ? 'تعذر الاتصال بالخادم. تأكد من الإنترنت ورابط الـ API: $apiBase'
        : raw;
    return ApiResponse(ok: false, message: msg);
  }
}

Future<ApiResponse<Map<String, dynamic>>> requestRegisterOtp({
  required String email,
  String? username,
  required String password,
  required String displayName,
  required String phone,
  String? birthDate,
  String? channel,
}) =>
    _post(
        username == null
            ? '/auth/register/request-otp'
            : '/auth/register/v2/request-otp',
        {
          if (username != null) 'username': username,
          'email': email,
          'password': password,
          'displayName': displayName,
          'phone': phone,
          if (birthDate != null) 'birthDate': birthDate,
          if (channel != null) 'channel': channel,
        });

Future<ApiResponse<Map<String, dynamic>>> requestPasswordResetOtp({
  required String email,
  String? channel,
}) =>
    _post('/auth/password/request-otp', {
      'email': email,
      if (channel != null) 'channel': channel,
    });

Future<ApiResponse<Map<String, dynamic>>> resetPasswordWithOtp({
  required String requestId,
  required String code,
  required String password,
}) =>
    _post('/auth/password/reset', {
      'requestId': requestId,
      'code': code,
      'password': password,
    });

Future<ApiResponse<Map<String, dynamic>>> verifyRegisterOtp({
  required String requestId,
  required String code,
}) =>
    _post('/auth/register/verify-otp', {
      'requestId': requestId,
      'code': code,
    });

// legacy alias
Future<ApiResponse<Map<String, dynamic>>> register({
  required String email,
  required String password,
  required String displayName,
  required String phone,
  String? birthDate,
}) =>
    requestRegisterOtp(
      email: email,
      password: password,
      displayName: displayName,
      phone: phone,
      birthDate: birthDate,
    );

Future<ApiResponse<Map<String, dynamic>>> login({
  required String email,
  required String password,
}) =>
    _post('/auth/login', {
      'email': email,
      'password': password,
    });

Future<ApiResponse<Map<String, dynamic>>> refreshAuthSession({
  required String token,
}) async {
  try {
    final res = await http.post(
      Uri.parse('$apiBase/auth/refresh'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(const Duration(seconds: 18));

    return ApiResponse.fromHttp(res);
  } catch (e) {
    final raw = e.toString();
    final lower = raw.toLowerCase();
    final looksLikeNetwork = lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('failed host lookup') ||
        lower.contains('timeout') ||
        lower.contains('handshake');
    final msg = looksLikeNetwork
        ? 'تعذر الاتصال بالخادم. تأكد من الإنترنت ورابط الـ API: $apiBase'
        : raw;
    return ApiResponse(ok: false, message: msg);
  }
}

//api_auth.dart

Future<ApiResponse<Map<String, dynamic>>> requestSocialChallenge(
        String provider) =>
    _post('/auth/social/challenge', {'provider': provider});
Future<ApiResponse<Map<String, dynamic>>> socialSignIn(
    {required String provider,
    required String challengeId,
    required String idToken,
    String? authorizationCode,
    String? username,
    String? displayName,
    bool acceptPhoneDeadline = false,
    String? linkToken}) async {
  final body = {
    'provider': provider,
    'challengeId': challengeId,
    'idToken': idToken,
    if (authorizationCode != null) 'authorizationCode': authorizationCode,
    if (username != null) 'username': username,
    if (displayName?.isNotEmpty ?? false) 'displayName': displayName,
    'acceptPhoneDeadline': acceptPhoneDeadline
  };
  if (linkToken == null) return _post('/auth/social/login', body);
  final res = await http.post(Uri.parse('$apiBase/auth/social/link'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $linkToken'
      },
      body: jsonEncode(body));
  return ApiResponse.fromHttp(res);
}

Future<ApiResponse<Map<String, dynamic>>> requestAccountPhoneOtp(
    String token, String phone) async {
  final res = await http.post(Uri.parse('$apiBase/auth/phone/request-otp'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $token'
      },
      body: jsonEncode({'phone': phone}));
  return ApiResponse.fromHttp(res);
}

Future<ApiResponse<Map<String, dynamic>>> verifyAccountPhoneOtp(
    String token, String requestId, String code) async {
  final res = await http.post(Uri.parse('$apiBase/auth/phone/verify-otp'),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $token'
      },
      body: jsonEncode({'requestId': requestId, 'code': code}));
  return ApiResponse.fromHttp(res);
}
