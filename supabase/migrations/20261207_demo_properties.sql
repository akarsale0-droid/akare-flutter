-- Mark listings created for customer demonstrations.
-- Apply in Supabase SQL Editor; no Service Role key is required.
alter table public.properties
  add column if not exists is_demo boolean not null default false;

-- Older databases may have this column without a default.
alter table public.properties
  alter column is_featured set default false;

create index if not exists properties_is_demo_idx
  on public.properties (is_demo);

-- Existing admin write policy already protects INSERT/UPDATE/DELETE with is_admin().
-- Keep visitor browsing limited to the existing published/read policy in this project.
