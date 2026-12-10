-- Store device model/manufacturer where browsers expose them.
alter table public.site_visitors
  add column if not exists device_model text,
  add column if not exists manufacturer text;

create or replace function public.record_lina_visitor(
  p_visitor_id uuid,
  p_device_type text,
  p_operating_system text,
  p_browser_name text,
  p_screen_class text,
  p_device_model text,
  p_manufacturer text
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
    visitor_id, device_type, operating_system, browser_name,
    screen_class, device_model, manufacturer
  ) values (
    p_visitor_id,
    left(coalesce(p_device_type, 'غير معروف'), 80),
    left(coalesce(p_operating_system, 'غير معروف'), 80),
    left(coalesce(p_browser_name, 'غير معروف'), 80),
    left(coalesce(p_screen_class, 'غير متاح'), 40),
    left(coalesce(p_device_model, 'الطراز غير متاح'), 120),
    left(coalesce(p_manufacturer, 'غير معروف'), 80)
  )
  on conflict (visitor_id) do nothing;
end;
$lina$;

revoke all on function public.record_lina_visitor(uuid, text, text, text, text, text, text) from public;
grant execute on function public.record_lina_visitor(uuid, text, text, text, text, text, text) to anon, authenticated;
