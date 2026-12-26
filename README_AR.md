# تطبيق العقارات — Flutter Android وWeb

يستخدم التطبيق Supabase للمصادقة وقاعدة البيانات، ويمكنه الآن رفع صور العقارات والإعلانات إلى Cloudinary بدل Supabase Storage. تظل صور Supabase القديمة قابلة للعرض، ويظل رفع الصور إلى Supabase هو السلوك الافتراضي إذا لم تُمرر إعدادات Cloudinary.

## إعداد Cloudinary (رفع غير موقّع)

1. أنشئ حسابًا في Cloudinary، ثم افتح **Dashboard** وانسخ **Cloud name**.
2. من **Settings → Upload → Upload presets** أنشئ preset جديدًا. اختر **Signing Mode: Unsigned**، واحفظ preset name.
3. قيّد preset قدر الإمكان: حدّد مجلد الرفع `aqarak` أو اترك التطبيق يضع الصور تحت `aqarak/properties` و`aqarak/paid-ads`؛ قيّد أنواع الملفات إلى الصور فقط، واضبط الحد الأقصى للحجم والجودة/التحويلات وفق الخيارات المتاحة في لوحة Cloudinary. اختبر هذه القيود بعد الحفظ.
4. مرّر `CLOUDINARY_CLOUD_NAME` و`CLOUDINARY_UPLOAD_PRESET` عند تشغيل التطبيق أو بنائه. لا تضع **API Secret** في التطبيق أو Git؛ التطبيق لا يحتاجه.

### القيم التي أرسلتها

اعتمادًا على نوع القيم وترتيبها، فسّرت البيانات المرسلة هكذا:

- Cloud name: `41afecd0-eba7-4e20-8e88-e8dba20042ae`
- Upload preset: `ml_default`

تحقق من لوحة Cloudinary أن UUID هو فعلًا **Cloud name** وأن `ml_default` هو اسم preset مضبوط على **Unsigned** قبل البناء. إذا كان الترتيب المقصود مختلفًا، بدّل القيمتين في أوامر البناء أدناه.

> إعداد الرفع unsigned يعني أن اسم Cloud والـ preset يظهران في التطبيق ويمكن إساءة استخدامهما إن كان preset مفتوحًا بلا قيود. قيّد preset وراقب الاستخدام. لتطبيق عام عالي الحركة، الأفضل تنفيذ الرفع الموقّع من خادم/وظيفة خلفية مع حماية ضد إساءة الاستخدام؛ لا تضف سر Cloudinary إلى Flutter.

## تشغيل التطبيق

```bash
flutter pub get
flutter run -d android \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY \
  --dart-define=CLOUDINARY_CLOUD_NAME=41afecd0-eba7-4e20-8e88-e8dba20042ae \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=ml_default
```

## بناء APK

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY \
  --dart-define=CLOUDINARY_CLOUD_NAME=41afecd0-eba7-4e20-8e88-e8dba20042ae \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=ml_default
```

لإيقاف Cloudinary والعودة إلى Supabase Storage، احذف معاملي `CLOUDINARY_CLOUD_NAME` و`CLOUDINARY_UPLOAD_PRESET` من أمر البناء. عند استخدام GitHub Actions، أضف القيمتين إلى Secrets باسم `CLOUDINARY_CLOUD_NAME` و`CLOUDINARY_UPLOAD_PRESET`.

## سلوك الصور والحذف

- يضغط التطبيق الصور ويصغّرها محليًا قبل الرفع؛ صور Cloudinary المصغرة تُقدّم بتحويل Cloudinary عند العرض.
- تُحفظ روابط Cloudinary في عمود `images` ضمن Supabase؛ لا يلزم تغيير مخطط قاعدة البيانات.
- روابط Supabase الموجودة تظل صالحة للعرض.
- لا يستطيع التطبيق حذف أصول Cloudinary بأمان من جهاز المستخدم؛ حذف العقار أو إزالة الصورة من الإعلان يحذف سجل/رابط الصورة لكن قد يترك الملف في Cloudinary. احذف الملفات غير المستخدمة من لوحة Cloudinary، أو أضف لاحقًا وظيفة خادم موقّعة للحذف.
- تفعيل Cloudinary لا ينقل تلقائيًا الصور الموجودة في Supabase. نقل الصور الحالية عملية مستقلة.
- الخطة المجانية لدى Cloudinary محدودة بحصص/استهلاك قابل للتغيير؛ راجع لوحة حسابك لمتابعة الحصة. Cloudinary يقلل التخزين/النقل المستهلك في Supabase ولا يوسّع حصته نفسها.

## إعداد Supabase

طبّق `supabase/schema.sql` وسياسات RLS والتغييرات الموجودة في `supabase/migrations` حسب تعليمات `supabase/README_AR.md`. لا تضع Service Role Key داخل التطبيق.

## التحقق

```bash
flutter analyze
flutter test
```
