-- Currency and editable publication date for properties.
alter table public.properties
  add column if not exists price_currency text not null default 'usd';
update public.properties set price_currency = 'usd' where price_currency is null;
alter table public.properties drop constraint if exists properties_price_currency_check;
alter table public.properties add constraint properties_price_currency_check
  check (price_currency in ('usd', 'syp'));
