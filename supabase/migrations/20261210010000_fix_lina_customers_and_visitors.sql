-- Repair LINA customer registration visibility and visitor tracking.
-- Public clients can record anonymous visitor metadata, but cannot read visitor rows.
-- Only authenticated users with app_metadata.role = 'admin' can list customer accounts.

create table if not exists public.site_visitors (
  visitor_id uuid primary key,
  first_seen timestamptz not null default now(),
  device_type text,
  operating_system text,
  browser_name text,
  screen_class text
);

alter table public.site_visitors enable row level security;

revoke all on table public.site_visitors from public, anon, authenticated;
grant select on table public.site_visitors to authenticated;
grant insert on table public.site_visitors to anon, authenticated;

drop policy if exists "Public can record site visitors" on public.site_visitors;
create policy "Public can record site visitors"
on public.site_visitors for insert to anon, authenticated
with check (visitor_id is not null);

drop policy if exists "Admins can read site visitors" on public.site_visitors;
create policy "Admins can read site visitors"
on public.site_visitors for select to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

create or replace function public.record_lina_visitor(
  p_visitor_id uuid,
  p_device_type text,
  p_operating_system text,
  p_browser_name text,
  p_screen_class text
)
returns void
language plpgsql
security invoker
set search_path = ''
as $lina$
begin
  if p_visitor_id is null then
    raise exception 'visitor_id is required';
  end if;

  insert into public.site_visitors (
    visitor_id, device_type, operating_system, browser_name, screen_class
  ) values (
    p_visitor_id,
    left(coalesce(p_device_type, 'غير معروف'), 80),
    left(coalesce(p_operating_system, 'غير معروف'), 80),
    left(coalesce(p_browser_name, 'غير معروف'), 80),
    left(coalesce(p_screen_class, 'غير متاح'), 40)
  )
  on conflict (visitor_id) do nothing;
end;
$lina$;

revoke all on function public.record_lina_visitor(uuid, text, text, text, text) from public;
grant execute on function public.record_lina_visitor(uuid, text, text, text, text) to anon, authenticated;

drop function if exists public.admin_list_lina_customers();

create function public.admin_list_lina_customers()
returns table (
  full_name text,
  email text,
  phone text,
  city text,
  device_type text,
  registered_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    coalesce(p.full_name, u.raw_user_meta_data ->> 'full_name', u.email)::text,
    u.email::text,
    coalesce(p.phone, u.raw_user_meta_data ->> 'phone')::text,
    coalesce(p.city, u.raw_user_meta_data ->> 'city')::text,
    p.device_type::text,
    u.created_at
  from auth.users as u
  left join public.profiles as p on p.user_id = u.id
  where (select auth.uid()) is not null
    and (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
  order by u.created_at desc;
$$;

revoke all on function public.admin_list_lina_customers() from public, anon;
grant execute on function public.admin_list_lina_customers() to authenticated;
