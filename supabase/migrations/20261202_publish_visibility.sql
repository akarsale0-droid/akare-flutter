-- Draft/publish visibility for property listings.
-- Apply after schema.sql and 20261201_property_features.sql.

alter table public.properties
  add column if not exists is_published boolean not null default true;

create index if not exists properties_published_idx
  on public.properties(is_published, is_featured desc, created_at desc);

-- Visitors can read published listings without calling the admin function.
-- Keep anon separate because anon must not need execute permission on is_admin().
drop policy if exists "properties_read_all" on public.properties;
drop policy if exists "properties_read_published_or_admin" on public.properties;
drop policy if exists "properties_read_published_anon" on public.properties;
drop policy if exists "properties_read_published_authenticated" on public.properties;

create policy "properties_read_published_anon" on public.properties
for select to anon
using (is_published = true);

create policy "properties_read_published_authenticated" on public.properties
for select to authenticated
using (is_published = true or (select public.is_admin()));

-- Ensure all writes, including DELETE, are restricted to administrators.
drop policy if exists "properties_admin_write" on public.properties;
create policy "properties_admin_write" on public.properties
for all to authenticated
using ((select public.is_admin()))
with check ((select public.is_admin()));
