# نبض | Nabd

تطبيق مراسلة Flutter يعمل مع Supabase للمصادقة وقاعدة البيانات والتحديثات الفورية والتخزين، مع أساس أولي للمكالمات عبر WebRTC.

## محتويات المستودع
- `lib/`: تطبيق Flutter وشاشات الدخول والمحادثات والخصوصية والمكالمات.
- `supabase/schema.sql`: الجداول وRLS وStorage وRealtime وRPC.
- `.github/workflows/build.yml`: تحليل Dart والاختبارات وبناء APK ورفع artifact.

## إعداد Supabase
1. أنشئ مشروعاً جديداً في Supabase.
2. افتح SQL Editor.
3. انسخ الملف `supabase/schema.sql` كاملاً ونفّذه.
4. في Authentication > Providers فعّل Email.
5. اضبط Email confirmation حسب سياسة التسجيل التي تريدها.
6. اضبط عنوان الموقع وروابط إعادة التوجيه في Authentication URL Configuration إذا كنت تستخدم Magic Link.

## إعداد GitHub Actions
من المستودع افتح Settings > Secrets and variables > Actions وأضف:
- `SUPABASE_URL`: Project URL من إعدادات API في Supabase.
- `SUPABASE_ANON_KEY`: Publishable/anon key من إعدادات API.
- `TURN_URL`: عنوان TURN اختياري لكنه موصى به للمكالمات عبر شبكات NAT.
- `TURN_USERNAME`: اسم مستخدم TURN.
- `TURN_CREDENTIAL`: كلمة مرور TURN.

لا تضف مطلقاً `service_role` أو Secret key إلى التطبيق أو إلى أي ملف في GitHub. التطبيق يحتاج فقط إلى مفتاح العميل publishable/anon مع سياسات RLS.

## البناء

يستخدم سير العمل Java 17 ويُنشئ ملفات Android الأساسية تلقائياً إذا لم تكن موجودة في المستودع.
افتح تبويب Actions ثم شغّل workflow باسم **Nabd Android APK** أو ادفع commit جديداً إلى main. عند نجاح البناء ستجد artifact باسم `Nabd-Android-APK` داخل تفاصيل التشغيل.

رابط متابعة البناء:
https://github.com/ahmed2756785-lang/-Nabd-/actions

## ملاحظات وظيفية وأمنية مهمة
- قاعدة البيانات ترفض إنشاء الحساب ما لم تصل بيانات موافقة صريحة على شروط الاستخدام وسياسة الخصوصية. يجب اعتماد نصوص قانونية فعلية وإصداراتها قبل الإطلاق.
- الملفات الخاصة تحفظ في Storage Buckets خاصة، ويجب أن يكون مسار ملف المحادثة بالشكل `conversation_uuid/user_uuid/file_uuid`.
- خدمة المكالمات الحالية هي طبقة WebRTC أولية لإرسال العرض وإشارات ICE. يلزم استكمال واجهة استقبال/قبول المكالمات واختبار TURN بين شبكات مختلفة قبل وصف المكالمات بأنها إنتاجية.
- لا توجد حتى الآن مزامنة كاملة للوسائط أو تسجيل صوتي أو دفع إشعارات أو تشفير طرفي E2EE. لا تستخدم التطبيق لتبادل بيانات حساسة قبل إكمال هذه المتطلبات واختبارات الاختراق.
- Presence وTyping indicators يجب تنفيذها باستخدام قنوات Realtime الخاصة والتحقق من عضوية القناة، وليس عبر كشف بيانات الجلسات للعامة.
- اختبر SQL في مشروع Supabase تجريبي أولاً، لأن أي تعديل على الجداول أو السياسات في مشروع إنتاجي يجب أن يمر عبر migrations واختبارات.


## Android CI
The Android APK workflow runs on pushes to `main` and can also be started manually from the Actions tab. The release artifact is named `Nabd-Android-APK`.
