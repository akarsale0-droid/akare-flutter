-- Promote the requested Supabase Auth account to administrator.
-- Run this in Supabase SQL Editor after the Auth user exists.
-- The password is intentionally not stored in SQL, the app, or Git.

update public.profiles as p
set role = 'admin'
from auth.users as u
where p.id = u.id
  and lower(u.email) = lower('akarsale0@gmail.com');

-- Verify that exactly the intended account has the administrator role.
select u.id, u.email, p.role
from auth.users as u
join public.profiles as p on p.id = u.id
where lower(u.email) = lower('akarsale0@gmail.com');
