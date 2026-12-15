-- Allow only authenticated admin accounts to manually block/unblock dates.
alter table public.booking_availability enable row level security;

grant select on table public.booking_availability to anon, authenticated;
grant insert, delete on table public.booking_availability to authenticated;
revoke insert, delete on table public.booking_availability from anon, public;

drop policy if exists "Admins can add blocked booking dates" on public.booking_availability;
create policy "Admins can add blocked booking dates"
on public.booking_availability
for insert
to authenticated
with check ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "Admins can remove blocked booking dates" on public.booking_availability;
create policy "Admins can remove blocked booking dates"
on public.booking_availability
for delete
to authenticated
using ((select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');
