alter table public.properties
  add column if not exists price_label text;

comment on column public.properties.price_label is
  'Optional display text for non-numeric prices, such as السعر عند التواصل.';
