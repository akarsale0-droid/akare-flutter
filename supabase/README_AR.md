# قاعدة بيانات تطبيق عقارك عنا على Supabase

يحتوي هذا المجلد على مخطط قاعدة البيانات وترقيات التطبيق.

## ترتيب التطبيق

نفّذ الملفات بالترتيب التالي داخل Supabase SQL Editor:

1. `schema.sql`
2. `migrations/20261201_property_features.sql`
3. `migrations/20261202_publish_visibility.sql`
4. `migrations/20261202_set_admin_account.sql` (راجع البريد الموجود داخله قبل التنفيذ)
5. `migrations/20261203_property_categories.sql`
6. `migrations/20261204_paid_ads.sql`
7. `migrations/20261205_paid_ads_grants.sql`
8. `migrations/20261206_fix_is_admin_permissions.sql`
9. `migrations/20261206_property_currency_and_published_at.sql`
10. `migrations/20261207_demo_properties.sql`
11. `migrations/20261208_admin_list_property_likes.sql`

الترحيل الأخير ينشئ دالة RPC تعرض الإعجابات مع اسم صاحب الإعجاب وبريده الإلكتروني داخل لوحة الإدارة فقط. لا يفتح قراءة جدول `auth.users` للمستخدمين أو للزوار؛ وتتحقق الدالة من صلاحية المدير قبل إرجاع أي بيانات.

## تنبيهات

- نفّذ الترقيات بالترتيب، واختبر التصفح كزائر ثم سجّل الدخول بحساب المدير.
- لا تضع مفتاح `Service Role` داخل التطبيق أو هذه الملفات.
- ترقيات البلاغات والتعليقات القديمة لا تُحذف؛ استُبدل عرض البلاغات في الواجهة بعرض الإعجابات فقط.
