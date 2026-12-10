create table if not exists public.site_visit_events (
  event_id uuid primary key default gen_random_uuid(),
  visitor_id uuid not null references public.site_visitors(visitor_id) on delete cascade,
  session_id uuid not null,
  visited_at timestamptz not null default now(),
  page_path text not null default '/',
  referrer_origin text
);

create index if not exists site_visit_events_visited_at_idx
  on public.site_visit_events (visited_at desc);
create index if not exists site_visit_events_visitor_id_idx
  on public.site_visit_events (visitor_id);

alter table public.site_visit_events enable row level security;
revoke all on public.site_visit_events from anon, authenticated;

drop policy if exists "Admins can read visit events" on public.site_visit_events;
create policy "Admins can read visit events"
on public.site_visit_events for select to authenticated
using ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

create or replace function public.record_lina_page_visit(
  p_visitor_id uuid,
  p_session_id uuid,
  p_page_path text,
  p_referrer_origin text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $lina$
begin
  if p_visitor_id is null or p_session_id is null then
    raise exception 'visitor and session identifiers are required';
  end if;

  insert into public.site_visit_events (
    visitor_id, session_id, page_path, referrer_origin
  ) values (
    p_visitor_id,
    p_session_id,
    left(coalesce(p_page_path, '/'), 300),
    left(nullif(p_referrer_origin, ''), 200)
  );
end;
$lina$;

revoke all on function public.record_lina_page_visit(uuid, uuid, text, text) from public;
grant execute on function public.record_lina_page_visit(uuid, uuid, text, text) to anon, authenticated;
