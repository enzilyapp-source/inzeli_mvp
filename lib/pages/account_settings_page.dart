import '../widgets/social_sign_in_buttons.dart';
import 'account_phone_verification_page.dart';
import 'dart:convert';
import '../widgets/challenge_rank_visuals.dart';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import '../biometric_auth.dart';
import '../push/one_signal_bridge.dart';
import '../state.dart';
import '../widgets/gold_app_icon.dart';
import 'signin_page.dart';

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage(
      {super.key,
      required this.app,
      required this.onAccount,
      required this.onAvatar,
      required this.onDelete});
  final AppState app;
  final VoidCallback onAccount, onAvatar, onDelete;
  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage>
    with WidgetsBindingObserver {
  bool _push = false;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readPush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readPush();
  }

  Future<void> _readPush() async {
    await OneSignalBridge.initialize();
    if (mounted) {
      setState(() => _push = OneSignalBridge.isInitialized &&
          OneSignal.Notifications.permission &&
          (OneSignal.User.pushSubscription.optedIn ?? false));
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _pushChanged(bool enabled) async {
    setState(() => _busy = true);
    try {
      await OneSignalBridge.initialize();
      if (!OneSignalBridge.isInitialized) {
        _message('الإشعارات غير متاحة على هذا الجهاز');
        return;
      }
      if (enabled) {
        final allowed = await OneSignal.Notifications.requestPermission(true);
        if (allowed) {
          await OneSignal.User.pushSubscription.optIn();
        }
      } else {
        await OneSignal.User.pushSubscription.optOut();
      }
      await _readPush();
    } catch (_) {
      _message('تعذر تعديل الإشعارات');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 20),
        Row(children: [
          Icon(icon, color: const Color(0xFFE9B666)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800)))
        ]),
        const SizedBox(height: 10),
        Container(
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .045),
                border: Border.all(color: Colors.white30),
                borderRadius: BorderRadius.circular(22)),
            child: Column(children: children)),
      ]);
  Widget _row(IconData icon, String title,
          {String? subtitle, VoidCallback? onTap, Widget? leading}) =>
      ListTile(
          leading: leading ?? Icon(icon, color: Colors.white),
          title: Text(title),
          subtitle: subtitle == null
              ? null
              : Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: onTap == null ? null : const Icon(Icons.chevron_left),
          onTap: onTap);
  Widget _avatar(AppState app) {
    ImageProvider? image;
    try {
      if (app.avatarBase64?.isNotEmpty ?? false) {
        image = MemoryImage(base64Decode(app.avatarBase64!));
      } else if (app.avatarPath?.isNotEmpty ?? false) {
        image = NetworkImage(app.avatarPath!);
      }
    } catch (_) {/* Fall back to initials for invalid older images. */}
    final name = app.displayName ?? app.name ?? '?';
    return buildAvatarThemeWidget(
        themeId: app.themeId,
        size: 42,
        animate: false,
        child: CircleAvatar(
            backgroundImage: image,
            child: image == null
                ? Text(name.isEmpty ? '?' : name.characters.first)
                : null));
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.app,
      builder: (context, _) {
        final app = widget.app;
        String tr(String ar, String en) => app.tr(ar: ar, en: en);
        return Directionality(
            textDirection:
                app.isEnglish ? TextDirection.ltr : TextDirection.rtl,
            child: Theme(
                data: Theme.of(context).copyWith(
                  switchTheme: SwitchThemeData(
                      thumbColor: WidgetStateProperty.resolveWith((states) =>
                          states.contains(WidgetState.selected)
                              ? Colors.white
                              : Colors.blueGrey),
                      trackColor: WidgetStateProperty.resolveWith((states) =>
                          states.contains(WidgetState.selected)
                              ? const Color(0xFFD9A14C)
                              : const Color(0xFF263B47))),
                  segmentedButtonTheme: SegmentedButtonThemeData(
                      style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.selected)
                                  ? const Color(0xFFE9BC70)
                                  : Colors.transparent),
                          foregroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.selected)
                                  ? const Color(0xFF112937)
                                  : Colors.white))),
                ),
                child: Scaffold(
                    backgroundColor: const Color(0xFF071D29),
                    appBar: AppBar(
                        backgroundColor: const Color(0xFF0D2532),
                        title: Text(tr('الإعدادات', 'Settings')),
                        centerTitle: true,
                        actions: const [
                          Padding(
                              padding: EdgeInsets.all(12),
                              child: GoldAppIcon(slot: 8))
                        ]),
                    body: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(18, 0, 18, 32),
                                children: [
                                  _section(tr('الحساب', 'Account'),
                                      Icons.person_outline, [
                                    _row(Icons.account_circle_outlined,
                                        app.displayName ?? app.name ?? '',
                                        subtitle: app.username == null
                                            ? app.publicId
                                            : '@${app.username}',
                                        leading: _avatar(app),
                                        onTap: widget.onAccount),
                                    _row(
                                        Icons.person_outline,
                                        tr('المعلومات الشخصية',
                                            'Personal information'),
                                        onTap: widget.onAccount),
                                    _row(Icons.email_outlined,
                                        tr('البريد الإلكتروني', 'Email'),
                                        subtitle: app.email,
                                        onTap: widget.onAccount),
                                    _row(Icons.phone_outlined,
                                        tr('رقم الجوال', 'Phone'),
                                        subtitle: app.phone,
                                        onTap: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) =>
                                                    AccountPhoneVerificationPage(
                                                        app: app)))),
                                    _row(
                                        Icons.image_outlined,
                                        tr('تغيير الصورة والإطار',
                                            'Photo and frame'),
                                        onTap: widget.onAvatar),
                                    _row(
                                        Icons.key,
                                        tr('تغيير كلمة المرور',
                                            'Change password'),
                                        onTap: () => showAccountPasswordReset(
                                            context, app.email ?? '')),
                                  ]),
                                  if (app.token != null)
                                    SocialSignInButtons(
                                        linkToken: app.token,
                                        onSession: (data) async {
                                          await app.setAuthFromBackend(
                                              token: data['token'],
                                              user: Map<String, dynamic>.from(
                                                  data['user']));
                                        }),
                                  _section(tr('التطبيق', 'Application'),
                                      Icons.phone_iphone, [
                                    Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Wrap(
                                            alignment:
                                                WrapAlignment.spaceBetween,
                                            spacing: 12,
                                            runSpacing: 10,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(tr('اللغة', 'Language')),
                                              SegmentedButton<String>(
                                                  segments: const [
                                                    ButtonSegment(
                                                        value: 'ar',
                                                        label: Text('العربية')),
                                                    ButtonSegment(
                                                        value: 'en',
                                                        label: Text('English'))
                                                  ],
                                                  selected: {
                                                    app.isEnglish ? 'en' : 'ar'
                                                  },
                                                  onSelectionChanged: (s) =>
                                                      app.setLanguage(s.first))
                                            ])),
                                    SwitchListTile(
                                        title: Text(tr('إشعارات التطبيق',
                                            'App notifications')),
                                        secondary: const Icon(
                                            Icons.notifications_outlined),
                                        value: _push,
                                        onChanged: _busy ? null : _pushChanged),
                                    SwitchListTile(
                                        title: Text(
                                            tr('كتم الصوت', 'Mute sounds')),
                                        secondary: const Icon(
                                            Icons.volume_off_outlined),
                                        value: app.soundMuted ?? false,
                                        onChanged: app.setSoundMuted),
                                    SwitchListTile(
                                        title: Text(tr('تسجيل الدخول بالبصمة',
                                            'Biometric sign-in')),
                                        subtitle:
                                            const Text('Face ID / Touch ID'),
                                        secondary:
                                            const Icon(Icons.fingerprint),
                                        value: app.biometricEnabled,
                                        onChanged: (v) async {
                                          if (v &&
                                              (!await BiometricAuthService
                                                      .isAvailable() ||
                                                  !await BiometricAuthService
                                                      .authenticate(
                                                          reason: tr(
                                                              'فعّل الدخول بالبصمة',
                                                              'Enable biometric sign-in')))) {
                                            _message(tr('لم يتم تفعيل البصمة',
                                                'Biometric sign-in was not enabled'));
                                            return;
                                          }
                                          app.setBiometricEnabled(v);
                                        }),
                                  ]),
                                  _section(tr('الخصوصية', 'Privacy'),
                                      Icons.shield_outlined, [
                                    SwitchListTile(
                                        title: Text(tr('إخفاء الملف الشخصي',
                                            'Hide profile')),
                                        subtitle: Text(tr('يخفي تفاصيلك العامة',
                                            'Hide your public profile details')),
                                        secondary: const Icon(
                                            Icons.visibility_off_outlined),
                                        value: app.profilePrivate ?? false,
                                        onChanged: app.setProfilePrivate)
                                  ]),
                                  _section(tr('حول التطبيق', 'About'),
                                      Icons.info_outline, [
                                    _row(Icons.info_outline,
                                        tr('عن التطبيق', 'About Enzily'),
                                        onTap: () => showAboutDialog(
                                                context: context,
                                                applicationName: 'Enzily إنزلي',
                                                children: [
                                                  Text(tr(
                                                      'نظّم ألعابك وتابع نتائجك وإنجازاتك.',
                                                      'Organize games and track results and achievements.'))
                                                ])),
                                  ]),
                                  if (app.isSignedIn) ...[
                                    const SizedBox(height: 30),
                                    OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.redAccent,
                                            side: const BorderSide(
                                                color: Colors.redAccent),
                                            padding: const EdgeInsets.all(18)),
                                        onPressed: () async {
                                          await app.clearAuth();
                                          if (!context.mounted) return;
                                          Navigator.pushAndRemoveUntil(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      SignInPage(app: app)),
                                              (_) => false);
                                        },
                                        icon: const Icon(Icons.logout),
                                        label: Text(
                                            tr('تسجيل الخروج', 'Log out'))),
                                    TextButton(
                                        onPressed: widget.onDelete,
                                        child: Text(
                                            tr('حذف الحساب', 'Delete account'),
                                            style: const TextStyle(
                                                color: Colors.redAccent)))
                                  ],
                                ]))))));
      });
}
