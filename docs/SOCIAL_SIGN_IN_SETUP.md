# تفعيل الدخول بقوقل وأبل — إنزلي

البرمجة مضافة، لكن أزرار الدخول مخفية افتراضيًا حتى تكتمل الإعدادات. لم تُنشأ إعدادات Google/Apple، ولم تُنفّذ أي عملية حذف على المستخدمين الفعليين. لا ترسل المفاتيح الخاصة أو Client Secrets في المحادثة أو تضفها للتطبيق.

## 1. حسابات Google

من Google Cloud / Google Auth Platform اختر مشروع الشركة، وأكمل Branding وAudience وبيانات التطبيق وروابط الخصوصية الفعلية. ابدأ بوضع Testing وأضف حسابات التجربة.

أنشئ OAuth Client IDs التالية:

- **Web application**: هذا هو Server Client ID المستخدم للتحقق من ID tokens؛ لا يحتاج التطبيق Client Secret.
- **iOS**: Bundle ID هو `com.enzily.app`.
- **Android**: Package name هو `com.enzily.app`. أضف SHA-1 الخاص **بـApp signing key من Google Play Console → App integrity**. أضف عميلًا لشهادة debug للتجربة المحلية وعميلًا لشهادة الرفع إذا كنت تجرب AAB/APK موقّعًا بها. شهادة Google Play قد تختلف عن شهادة الرفع المحلية.

احتفظ بالمعرّفات العامة. ضع Web Client ID في `GOOGLE_SERVER_CLIENT_ID` ومعرّف iOS في `GOOGLE_IOS_CLIENT_ID` بملف البناء المحلي. ضع الجمهور المسموح به في السيرفر ضمن `GOOGLE_CLIENT_IDS` مفصولًا بفواصل؛ ابدأ بمعرّف Web وأضف معرّفات التطبيقات المستخدمة عند الحاجة.

لتجهيز callback الخاص بقوقل على iOS، بعد وضع المعرّف الحقيقي:

```sh
python3 scripts/configure_social_ios.py --google-ios-client-id 'YOUR_IOS_CLIENT_ID.apps.googleusercontent.com'
```

الأداة تضيف معرّف Google العام وURL scheme المعكوس، وتحافظ على بقية روابط التطبيق. راجع التغيير بـgit diff. خيار `--dry-run` يفحص الطلب بدون تعديل الملفات.

## 2. حساب Apple Developer

1. في Certificates, Identifiers & Profiles افتح App ID `com.enzily.app` وفعّل **Sign in with Apple** كـPrimary App ID.
2. افتح `ios/Runner.xcworkspace` في Xcode. على Runner → Signing & Capabilities أضف Sign in with Apple وحدّث ملفات التوقيع. فريق المشروع الحالي `6V7N4653P4`.
3. يمكن تجهيز entitlement محليًا بعد تفعيل App ID بالأمر التالي؛ هذا الأمر لا يفعّل الميزة لدى Apple ولا يجدد ملف التوقيع بدلًا عنك:

```sh
python3 scripts/configure_social_ios.py --enable-apple
```

4. لدخول Apple من **أندرويد** أنشئ Services ID واربطه بـPrimary App ID. في إعدادات الويب أضف domain:

   `inzeli-api-6heq.onrender.com`

   وReturn URL المطابق حرفيًا:

   `https://inzeli-api-6heq.onrender.com/api/auth/social/apple/callback`

5. أنشئ Sign in with Apple Key مرتبطًا بالتطبيق، وسجّل Key ID وTeam ID. ملف `.p8` **للسيرفر فقط**؛ احفظه في مكان الشركة الآمن وأضفه كمتغير سري في Render، ولا تضعه في Flutter أو Git.
6. ضع Bundle ID وServices ID ضمن `APPLE_CLIENT_IDS` بالسيرفر. ضع Services ID أيضًا في `APPLE_SERVICE_ID`، وReturn URL في `APPLE_REDIRECT_URI`. التطبيق يستخدم Services ID على أندرويد، والـBundle ID على iOS.

السيرفر يتبادل authorization code، ويتحقق من التوقيع/الجمهور/المُصدر/المدة والـnonce، ويحفظ refresh token الخاص بأبل بتشفير AES-GCM ليستطيع إلغاء ربطه عند حذف الحساب. يلزم مفتاح مستقل من 32 بايت Base64 باسم `AUTH_IDENTITY_ENCRYPTION_KEY`. أنشئه محليًا بأداة مثل `openssl rand -base64 32` ثم خزّنه كسر في Render؛ لا تطبعه في سجلات التطبيق أو المحادثة ولا تغيّره دون خطة لترحيل التشفير.

## 3. إعدادات السيرفر في Render

راجع قالب `inzeli-api/docs/social-auth.env.example`. إعدادات التفعيل الأساسية:

```text
SOCIAL_AUTH_ENABLED=true
GOOGLE_CLIENT_IDS=<approved client IDs, comma separated>
APPLE_CLIENT_IDS=com.enzily.app,<Apple Services ID>
APPLE_SERVICE_ID=<Apple Services ID>
APPLE_REDIRECT_URI=https://inzeli-api-6heq.onrender.com/api/auth/social/apple/callback
APPLE_TEAM_ID=6V7N4653P4
APPLE_KEY_ID=<Apple key ID>
APPLE_PRIVATE_KEY=<secret .p8 contents; escaped newlines are supported>
AUTH_IDENTITY_ENCRYPTION_KEY=<secret Base64 key of 32 bytes>
SOCIAL_PHONE_CLEANUP_ENABLED=true
```

لا تغيّر إعدادات مزود OTP الحالي. توثيق رقم الجوال يقبل رمزًا مُرسلًا إلى الهاتف عبر SMS/المسار الهاتفي البديل الموجود؛ OTP الإيميل لا يوثّق الهاتف. إعدادات Twilio/Infobip الحالية تبقى مستقلة عن مفاتيح Google/Apple.

**ابدأ على staging**. خذ نسخة احتياطية من قاعدة البيانات، طبّق الترحيلات المراجعة أولًا، ثم انشر السيرفر المطابق. `Dockerfile` يشغّل السيرفر ولا ينفّذ migration تلقائيًا. يوجد ترحيل حفظ تقدم الأنواط ثم ترحيل social login؛ لا تنشر هذا الكود على schema قديمة. أعمدة المهلة لا تُملأ للحسابات القديمة، فلا تدخل بالحذف.

## 4. إعدادات بناء التطبيق

انسخ `config/social-sign-in.example.json` إلى `config/social-sign-in.local.json`، وضع **المعرّفات العامة فقط**. اضبط `SOCIAL_AUTH_ENABLED` و`APPLE_SIGN_IN_ENABLED` إلى true بعد تفعيل إعدادات Apple أعلاه. لا تضف Client Secret أو `.p8` أو مفتاح التشفير لهذا الملف.

عند تجهيز الإصدار الجديد مرّر الملف للبناء:

```sh
flutter build appbundle --release --target lib/main.dart --dart-define-from-file=config/social-sign-in.local.json
flutter build ipa --release --target lib/main.dart --dart-define-from-file=config/social-sign-in.local.json --export-options-plist=<release>/ExportOptions.plist
```

يجب رفع إصدار جديد برقم جديد. ملفات **10.0.36 (44)** المحفوظة سابقًا لا تشمل هذه الإضافة ولا تعديلات ديسمبر.

## 5. السياسة التي اعتمدها المالك

- الحساب الذي يُنشأ لأول مرة بقوقل أو أبل فقط يأخذ موعد توثيق بعد **7×24 ساعة**. تظهر الموافقة على الحذف الدائم قبل الإنشاء، ثم الموعد وإجراء التوثيق بالملف الشخصي.
- الحساب القديم لا تُضاف له مهلة عند ربط Google/Apple. الربط يتطلب جلسة الحساب القديم وإثبات هوية المزود؛ **لا يوجد دمج تلقائي بمجرد تطابق الإيميل**.
- إدخال رقم الهاتف وحده لا يحجزه ولا يثبت ملكيته؛ لا يُثبت إلا بعد OTP صحيح مرتبط بالمستخدم وبتحدٍّ واحد غير مستعمل، ثم تُلغى المهلة.
- بعد انتهاء المهلة تتوقف صلاحية بدء مباريات جديدة. المهمة تفحص الحسابات المستحقة دوريًا كل ساعة، وتعيد فحص التوثيق داخل transaction وقفل صف قبل الحذف. الحسابات القديمة، والموثّقة، وذات المهلة التي لم تنته، مستثناة.
- لتجنب الإضرار بالآخرين يتأجل الحذف ما دامت هناك غرفة مفتوحة/رهان غير محسوم. يستطيع اللاعب تسوية نتيجته/القيد الحالي أو إلغاء غرفته، ثم تتم إزالة الحساب في فحص لاحق. حذف الحساب نهائي، بما فيه بياناته ورصيده وإنجازاته؛ محفوظات النتائج العامة تُزال منها هويته بدل تعديل نتائج اللاعبين الباقين. الديوانيات المشتركة لا تُحذف بسبب انتهاء حساب مالكها؛ تبقى قابلة لإعادة إسنادها من الإدارة.
- يوجد تنبيه داخل التطبيق عندما يبقى أقل من يوم، مع تحذير دائم بملفه. إلغاء رموز Apple جزء من الحذف؛ فشل خدمة Apple يؤخر الحذف لإعادة المحاولة ولا يتجاوز التحقق.

## 6. تجربة القبول قبل الإنتاج

جرّب حسابًا جديدًا بكل مزود على آيفون وأندرويد، إخفاء إيميل Apple، إلغاء نافذة الدخول، اسم مستخدم محجوز، وربط حساب قديم دون تغيير ID أو نقاطه. جرّب OTP صحيحًا وخاطئًا وإعادة استخدامه وتكرار الرقم وطلبًا لحساب آخر. اختبر سياسة الحذف ببيانات مصطنعة على staging/local فقط، مع حساب قديم بلا OTP وحساب موثّق ومباراة مفتوحة. لا تُقصّر مهلة حساب فعلي للتجربة. تأكد من تشغيل مهمة التنظيف ومراقبة `SOCIAL_EXPIRY_RETRY_REQUIRED` قبل فتح التسجيل للعامة.

التحقق الآلي يستخدم رموزًا ومفاتيح محلية مصطنعة، وSMS مُحاكى وقاعدة PostgreSQL محلية. لا يغني عن تجربة فعلية بمفاتيح Google/Apple ومزود الرسائل؛ هذه الإعدادات لم يوفّرها المالك بعد.

المراجع الرسمية: [Google iOS backend verification](https://developers.google.com/identity/sign-in/ios/backend-auth)، [Google Flutter package](https://pub.dev/packages/google_sign_in/versions/7.2.0)، [Apple Flutter setup and Android callback](https://pub.dev/packages/sign_in_with_apple/versions/7.0.1)، [Apple account management](https://developer.apple.com/design/human-interface-guidelines/managing-accounts).

ملفات التنفيذ: `lib/social_sign_in.dart` و`lib/widgets/social_sign_in_buttons.dart` للدخول، `account_phone_verification_page.dart` للتوثيق، `AccountSettingsPage` للربط، و`AppState` لحالة التوثيق والموعد. في السيرفر: `auth.service.ts` للتدفقات، `social-provider.ts` للتحقق والتشفير/الإلغاء، `social-expiry.service.ts` للمهلة والحذف، و`jwt.strategy.ts` للتحقق من بقاء الحساب وصلاحياته. شعار Google مأخوذ دون تعديل من مصدره الرسمي: https://developers.google.com/identity/images/g-logo.png.
