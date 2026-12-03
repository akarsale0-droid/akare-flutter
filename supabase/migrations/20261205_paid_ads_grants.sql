-- منح صلاحيات PostgreSQL الأساسية لجدول الإعلانات.
-- التحكم الفعلي بمن يستطيع القراءة أو التعديل يبقى عبر RLS والسياسات السابقة.
grant select on table public.paid_ads to anon, authenticated;
grant insert, update, delete on table public.paid_ads to authenticated;
