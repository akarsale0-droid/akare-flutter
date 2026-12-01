-- Aqark Ana: property features, analytics and comment moderation
-- Apply this migration in Supabase SQL Editor after schema.sql.

alter table public.properties
  add column if not exists property_type text not null default 'apartment'
    check (property_type in ('apartment', 'villa', 'land', 'shop', 'office', 'warehouse', 'other')),
  add column if not exists latitude double precision,
  add column if not exists longitude double precision,
  add column if not exists is_featured boolean not null default false,
  add column if not exists old_price numeric,
  add column if not exists views_count bigint not null default 0,
  add column if not exists updated_at timestamptz not null default now();

alter table public.properties
  drop constraint if exists properties_old_price_check;
alter table public.properties
  add constraint properties_old_price_check
  check (old_price is null or old_price >= price);

create index if not exists properties_featured_created_idx
  on public.properties (is_featured desc, created_at desc);
create index if not exists properties_price_idx
  on public.properties (price);
create index if not exists properties_type_idx
  on public.properties (property_type);

create or replace function public.set_properties_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists properties_set_updated_at on public.properties;
create trigger properties_set_updated_at
before update on public.properties
for each row execute function public.set_properties_updated_at();

-- Anonymous and authenticated visitors can record a view; only admins can read aggregates.
create table if not exists public.property_views (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  session_id text,
  created_at timestamptz not null default now(),
  constraint property_views_actor_check check (user_id is not null or session_id is not null)
);
create index if not exists property_views_property_created_idx
  on public.property_views(property_id, created_at desc);

alter table public.property_views enable row level security;
grant insert on table public.property_views to anon, authenticated;
grant select on table public.property_views to authenticated;

drop policy if exists "property_views_insert" on public.property_views;
create policy "property_views_insert" on public.property_views
for insert to anon, authenticated
with check (
  property_id is not null and
  (user_id is null or user_id = (select auth.uid()))
);
drop policy if exists "property_views_admin_read" on public.property_views;
create policy "property_views_admin_read" on public.property_views
for select to authenticated
using ((select public.is_admin()));

create or replace function public.record_property_view(
  p_property_id uuid,
  p_session_id text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.property_views(property_id, user_id, session_id)
  values (p_property_id, auth.uid(), nullif(trim(p_session_id), ''));
  update public.properties
  set views_count = views_count + 1
  where id = p_property_id;
end;
$$;
revoke all on function public.record_property_view(uuid, text) from public;
grant execute on function public.record_property_view(uuid, text) to anon, authenticated;

alter table public.property_comments
  add column if not exists status text not null default 'visible'
    check (status in ('visible', 'hidden', 'removed'));

create table if not exists public.comment_reports (
  id uuid primary key default gen_random_uuid(),
  comment_id uuid not null references public.property_comments(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reason text not null check (length(btrim(reason)) between 3 and 300),
  status text not null default 'open'
    check (status in ('open', 'reviewed', 'dismissed', 'actioned')),
  created_at timestamptz not null default now(),
  unique(comment_id, reporter_id)
);
create index if not exists comment_reports_status_created_idx
  on public.comment_reports(status, created_at desc);

alter table public.comment_reports enable row level security;
grant select, insert on table public.comment_reports to authenticated;
grant update, delete on table public.comment_reports to authenticated;

drop policy if exists "comment_reports_insert_own" on public.comment_reports;
create policy "comment_reports_insert_own" on public.comment_reports
for insert to authenticated
with check (reporter_id = (select auth.uid()));
drop policy if exists "comment_reports_read_own_or_admin" on public.comment_reports;
create policy "comment_reports_read_own_or_admin" on public.comment_reports
for select to authenticated
using (reporter_id = (select auth.uid()) or (select public.is_admin()));
drop policy if exists "comment_reports_admin_update" on public.comment_reports;
create policy "comment_reports_admin_update" on public.comment_reports
for update to authenticated
using ((select public.is_admin()))
with check ((select public.is_admin()));
drop policy if exists "comment_reports_admin_delete" on public.comment_reports;
create policy "comment_reports_admin_delete" on public.comment_reports
for delete to authenticated
using ((select public.is_admin()));

-- Users may see only visible comments; admins can see all comments for moderation.
drop policy if exists "property_comments_read" on public.property_comments;
create policy "property_comments_read" on public.property_comments
for select to anon, authenticated
using (status = 'visible' or (select public.is_admin()));

grant update on table public.property_comments to authenticated;
drop policy if exists "property_comments_update_admin" on public.property_comments;
create policy "property_comments_update_admin" on public.property_comments
for update to authenticated
using ((select public.is_admin()))
with check ((select public.is_admin()));
