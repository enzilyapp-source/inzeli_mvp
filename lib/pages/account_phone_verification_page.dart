import 'package:flutter/material.dart';
import '../state.dart';
import '../api_auth.dart';

class AccountPhoneVerificationPage extends StatefulWidget {
  const AccountPhoneVerificationPage({super.key, required this.app});
  final AppState app;
  @override
  State<AccountPhoneVerificationPage> createState() =>
      _AccountPhoneVerificationPageState();
}

class _AccountPhoneVerificationPageState
    extends State<AccountPhoneVerificationPage> {
  final _phone = TextEditingController(), _code = TextEditingController();
  String? _request;
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _phone.text = widget.app.phone ?? '+965';
  }

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = widget.app.token;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      final result = _request == null
          ? await requestAccountPhoneOtp(token, _phone.text.trim())
          : await verifyAccountPhoneOtp(token, _request!, _code.text.trim());
      if (!mounted) return;
      if (!result.ok || result.data == null) {
        setState(() => _message = result.message);
        return;
      }
      if (_request == null) {
        setState(() {
          _request = result.data!['requestId']?.toString();
          _message = 'تم إرسال رمز التحقق إلى رقمك';
        });
      } else {
        final data = result.data!;
        await widget.app.setAuthFromBackend(
            token: data['token'],
            user: Map<String, dynamic>.from(data['user']));
        if (mounted) Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر الاتصال. حاول مرة ثانية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
          appBar: AppBar(title: const Text('توثيق رقم الجوال')),
          body: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                    const Text('وثّق رقمك برمز التحقق المرسل إلى الجوال.'),
                    if (widget.app.phoneVerificationDueAt != null)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                              'لازم يكتمل التوثيق قبل ${widget.app.phoneVerificationDueAt!.toLocal()}. بعدها يُحذف الحساب نهائيًا إذا لم توثّقه.')),
                    TextField(
                        controller: _phone,
                        enabled: !_busy && _request == null,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                            labelText: 'رقم الجوال مع رمز الدولة')),
                    if (_request != null)
                      TextField(
                          controller: _code,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration:
                              const InputDecoration(labelText: 'رمز التحقق')),
                    if (_message != null)
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_message!)),
                    FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy
                            ? 'جارٍ التنفيذ…'
                            : _request == null
                                ? 'إرسال الرمز'
                                : 'تأكيد الرقم')),
                    if (_request != null)
                      TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _request = null;
                                    _code.clear();
                                    _message = null;
                                  }),
                          child:
                              const Text('تغيير الرقم أو إعادة إرسال الرمز')),
                  ])))));
}
