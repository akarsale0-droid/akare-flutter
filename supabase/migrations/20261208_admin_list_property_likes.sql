-- List property likes for the admin moderation page without exposing auth.users to clients.
create or replace function public.admin_list_property_likes()
returns table (
  reaction_id uuid,
  property_id uuid,
  property_title text,
  user_id uuid,
  user_name text,
  user_email text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception using errcode = '42501', message = 'Admin access required';
  end if;

  return query
  select
    r.id,
    r.property_id,
    p.title::text,
    r.user_id,
    coalesce(
      nullif(btrim(pr.full_name), ''),
      nullif(btrim(u.raw_user_meta_data ->> 'full_name'), ''),
      'مستخدم'
    )::text,
    u.email::text,
    r.created_at
  from public.property_reactions as r
  join public.properties as p on p.id = r.property_id
  left join public.profiles as pr on pr.id = r.user_id
  left join auth.users as u on u.id = r.user_id
  where r.reaction_type = 'like'
  order by r.created_at desc;
end;
$$;

revoke all on function public.admin_list_property_likes() from public;
revoke all on function public.admin_list_property_likes() from anon;
grant execute on function public.admin_list_property_likes() to authenticated;
