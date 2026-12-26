-- Real-estate app schema for Supabase.
-- Apply once with Supabase MCP apply_migration or the Supabase SQL Editor.

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  role text not null default 'user' check (role in ('user', 'admin'))
);

create table if not exists public.properties (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(btrim(title)) > 0),
  price numeric not null check (price >= 0),
  price_label text,
  city text,
  area numeric check (area is null or area >= 0),
  rooms integer check (rooms is null or rooms >= 0),
  type text not null default 'sale' check (type in ('sale', 'rent')),
  description text,
  contact_phone text,
  images text[] not null default '{}',
  sold boolean not null default false,
  is_demo boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists properties_created_at_idx
  on public.properties (created_at desc);
create index if not exists properties_type_created_at_idx
  on public.properties (type, created_at desc);
create index if not exists properties_is_demo_idx
  on public.properties (is_demo);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, new.raw_user_meta_data ->> 'full_name')
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- Backfill profiles for accounts that existed before this schema was applied.
insert into public.profiles (id, full_name)
select id, raw_user_meta_data ->> 'full_name'
from auth.users
on conflict (id) do nothing;

create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;

alter table public.profiles enable row level security;
alter table public.properties enable row level security;

grant usage on schema public to anon, authenticated;
grant select on table public.profiles to authenticated;
grant select on table public.properties to anon, authenticated;
grant insert, update, delete on table public.properties to authenticated;

drop policy if exists "profile_select_own" on public.profiles;
create policy "profile_select_own" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

drop policy if exists "properties_read_all" on public.properties;
create policy "properties_read_all" on public.properties
for select to anon, authenticated
using (true);

drop policy if exists "properties_admin_write" on public.properties;
create policy "properties_admin_write" on public.properties
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Listings use public image URLs, but only admins may upload or delete images.
insert into storage.buckets (id, name, public)
values ('property-images', 'property-images', true)
on conflict (id) do nothing;

drop policy if exists "images_read" on storage.objects;
create policy "images_read" on storage.objects
  for select to public
  using (bucket_id = 'property-images');

drop policy if exists "images_admin_insert" on storage.objects;
create policy "images_admin_insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'property-images' and (select public.is_admin()));

drop policy if exists "images_admin_delete" on storage.objects;
create policy "images_admin_delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'property-images' and (select public.is_admin()));

-- Social interactions for property posts.
create table if not exists public.property_reactions (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  reaction_type text not null check (reaction_type in ('like', 'favorite', 'emoji')),
  emoji text,
  created_at timestamptz not null default now(),
  unique (property_id, user_id, reaction_type),
  check ((reaction_type = 'emoji' and emoji is not null and length(emoji) between 1 and 8) or (reaction_type <> 'emoji' and emoji is null))
);

create table if not exists public.property_comments (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  body text not null check (length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);

create index if not exists property_reactions_property_idx on public.property_reactions (property_id);
create index if not exists property_comments_property_created_idx on public.property_comments (property_id, created_at desc);

alter table public.property_reactions enable row level security;
alter table public.property_comments enable row level security;

grant select on table public.property_reactions to anon, authenticated;
grant insert, update, delete on table public.property_reactions to authenticated;
grant select on table public.property_comments to anon, authenticated;
grant insert, delete on table public.property_comments to authenticated;

drop policy if exists "property_reactions_read" on public.property_reactions;
create policy "property_reactions_read" on public.property_reactions
  for select to anon, authenticated using (true);

drop policy if exists "property_reactions_insert_own" on public.property_reactions;
create policy "property_reactions_insert_own" on public.property_reactions
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists "property_reactions_update_own" on public.property_reactions;
create policy "property_reactions_update_own" on public.property_reactions
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "property_reactions_delete_own" on public.property_reactions;
create policy "property_reactions_delete_own" on public.property_reactions
  for delete to authenticated using (user_id = (select auth.uid()));

drop policy if exists "property_comments_read" on public.property_comments;
create policy "property_comments_read" on public.property_comments
  for select to anon, authenticated using (true);

drop policy if exists "property_comments_insert_own" on public.property_comments;
create policy "property_comments_insert_own" on public.property_comments
  for insert to authenticated with check (user_id = (select auth.uid()));

drop policy if exists "property_comments_delete_own_or_admin" on public.property_comments;
create policy "property_comments_delete_own_or_admin" on public.property_comments
  for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
-- Currency and editable publication date for properties.
alter table public.properties
  add column if not exists price_currency text not null default 'usd';
update public.properties set price_currency = 'usd' where price_currency is null;
alter table public.properties drop constraint if exists properties_price_currency_check;
alter table public.properties add constraint properties_price_currency_check
  check (price_currency in ('usd', 'syp'));
