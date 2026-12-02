import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../social_sign_in.dart';
import '../api_auth.dart';
import '../username_rules.dart';

class SocialSignInButtons extends StatefulWidget {
  const SocialSignInButtons(
      {super.key, required this.onSession, this.linkToken});
  final Future<void> Function(Map<String, dynamic>) onSession;
  final String? linkToken;
  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons> {
  bool _busy = false;
  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _signIn(String provider) async {
    setState(() => _busy = true);
    try {
      final credential = await NativeSocialSignIn.authenticate(provider);
      ApiResponse<Map<String, dynamic>> result =
          await credential.submit(linkToken: widget.linkToken);
      if (!mounted) return;
      if (!result.ok && result.code == 'USERNAME_REQUIRED') {
        final username = TextEditingController(),
            name = TextEditingController(text: credential.displayName ?? '');
        final form = GlobalKey<FormState>();
        final accepted = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('إكمال الحساب'),
                    content: SingleChildScrollView(
                        child: Form(
                            key: form,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                      'لازم توثّق رقم جوالك خلال ٧ أيام من إنشاء الحساب. إذا ما توثّق، ينحذف الحساب نهائيًا مع بياناته ورصيده وإنجازاته.'),
                                  TextFormField(
                                      controller: name,
                                      decoration: const InputDecoration(
                                          labelText: 'الاسم'),
                                      maxLength: 40,
                                      validator: (v) =>
                                          (v?.trim().isEmpty ?? true)
                                              ? 'أدخل الاسم'
                                              : null),
                                  TextFormField(
                                      controller: username,
                                      decoration: const InputDecoration(
                                          labelText: 'اسم المستخدم الفريد'),
                                      textDirection: TextDirection.ltr,
                                      validator: (v) =>
                                          usernameValidationError(v ?? '')),
                                ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('إلغاء')),
                      FilledButton(
                          onPressed: () {
                            if (form.currentState!.validate()) {
                              Navigator.pop(ctx, true);
                            }
                          },
                          child: const Text('أوافق وأنشئ الحساب'))
                    ]));
        if (accepted == true) {
          result = await credential.submit(
              username: username.text.trim(),
              name: name.text.trim(),
              consent: true);
        }
        username.dispose();
        name.dispose();
        if (accepted != true) return;
      }
      if (!result.ok || result.data == null) {
        _message(result.code == 'ACCOUNT_LINK_REQUIRED'
            ? 'عندك حساب سابق بهذا الإيميل. ادخل بالطريقة القديمة، وبعدها اربط قوقل أو أبل من الإعدادات.'
            : result.message);
        return;
      }
      await widget.onSession(result.data!);
    } catch (error) {
      if (!NativeSocialSignIn.cancelled(error)) {
        _message('تعذر إكمال الدخول. تأكد من الاتصال وإعدادات تسجيل الدخول.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeSocialSignIn.googleAvailable &&
        !NativeSocialSignIn.appleAvailable) {
      return const SizedBox.shrink();
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      if (NativeSocialSignIn.googleAvailable)
        OutlinedButton.icon(
            onPressed: _busy ? null : () => _signIn('google'),
            icon: Image.asset('lib/assets/ui/google_g.png',
                width: 20, height: 20),
            style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF303030)),
            label: Text(widget.linkToken == null
                ? 'المتابعة باستخدام Google'
                : 'ربط حساب Google')),
      if (NativeSocialSignIn.appleAvailable)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: IgnorePointer(
                ignoring: _busy,
                child: SignInWithAppleButton(
                    text: widget.linkToken == null
                        ? 'المتابعة باستخدام Apple'
                        : 'ربط حساب Apple',
                    onPressed: () => _signIn('apple')))),
      if (_busy) const LinearProgressIndicator(),
    ]);
  }
}
