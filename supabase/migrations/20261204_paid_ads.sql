-- إعلانات مدفوعة يضيفها المدير فقط
create table if not exists public.paid_ads (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(trim(title)) between 2 and 120),
  description text,
  image_url text,
  target_url text not null check (target_url ~* '^(https?://|whatsapp://|mailto:|tel:)'),
  platform text not null default 'other' check (platform in ('facebook','whatsapp','instagram','telegram','website','other')),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  clicks_count bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists paid_ads_active_order_idx
  on public.paid_ads (is_active, sort_order, created_at desc);

alter table public.paid_ads enable row level security;

drop policy if exists paid_ads_public_read on public.paid_ads;
create policy paid_ads_public_read on public.paid_ads
  for select to anon, authenticated
  using (
    is_active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at >= now())
  );

drop policy if exists paid_ads_admin_read on public.paid_ads;
create policy paid_ads_admin_read on public.paid_ads
  for select to authenticated
  using (public.is_admin());

drop policy if exists paid_ads_admin_insert on public.paid_ads;
create policy paid_ads_admin_insert on public.paid_ads
  for insert to authenticated
  with check (public.is_admin());

drop policy if exists paid_ads_admin_update on public.paid_ads;
create policy paid_ads_admin_update on public.paid_ads
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists paid_ads_admin_delete on public.paid_ads;
create policy paid_ads_admin_delete on public.paid_ads
  for delete to authenticated
  using (public.is_admin());

create or replace function public.record_paid_ad_click(p_ad_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.paid_ads
  set clicks_count = clicks_count + 1, updated_at = now()
  where id = p_ad_id
    and is_active = true
    and (starts_at is null or starts_at <= now())
    and (ends_at is null or ends_at >= now());
end;
$$;

grant execute on function public.record_paid_ad_click(uuid) to anon, authenticated;
