-- يسمح بقيمة price = 0 عندما يكون السعر عبارة نصية مثل «السعر عند التواصل».
-- يبقى السعر الرقمي السالب مرفوضًا.
alter table public.properties
  drop constraint if exists properties_price_value_check;

alter table public.properties
  add constraint properties_price_value_check
  check (price >= 0);
