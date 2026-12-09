-- CLS Operations Hub: access control (Admin and NOC).
-- Run this ONCE in Supabase: SQL Editor, New query, paste all, Run.
--
--   Admin : sees and edits everything and manages who can sign in.
--   NOC   : sees and edits ONLY the NOC module (alarms, link throughput, power and environment,
--           Ethernet items) and the Generator module (load, fuel and tanks, filters). NOC users can also READ the staff list and the roster, because the
--           NOC forms ask "Sign by your name", but they cannot change them.
--   A login with no row in Users & access can sign in but sees nothing.
--
-- Everyone who already has a login when you run this becomes Admin, so nobody is locked out.
-- Afterwards open the hub, go to "Users & access" and change the NOC people to NOC.
-- Do not run supabase-setup.sql again after this script: it would reopen all data to every user.

-- 1. Who is who. Roles live in the same records table, collection "userRoles".
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select lower(data->>'role') from public.records
  where collection = 'userRoles'
    and lower(data->>'email') = lower(coalesce(auth.jwt() ->> 'email', ''))
  limit 1
$$;
revoke all on function public.my_role() from public, anon;
grant execute on function public.my_role() to authenticated;

-- 2. Which collections belong to the NOC module.
create or replace function public.noc_collection(c text) returns boolean
language sql immutable as $$
  select c = any (array['circuits','traffic','alarms','pfe','env','ups','rectifier','atsmdb',
    'cienaPorts','devicePorts','vlans','devices','ips','asns','prefixes','routerIps','incidents','manholes',
    'genLoad','fuel','filterChanges','filterOrders'])
$$;
create or replace function public.noc_readonly(c text) returns boolean
language sql immutable as $$ select c = any (array['staff','roster']) $$;

-- 3. Existing logins become Admin (so you keep full access).
insert into public.records (collection, id, data)
select 'userRoles', 'ur-' || substr(md5(lower(email)), 1, 12),
       jsonb_build_object('email', lower(email), 'role', 'Admin', 'note', 'Existing login at setup')
from auth.users where email is not null
on conflict (collection, id) do nothing;

-- 4. Replace the open team policies with role policies.
alter table public.records enable row level security;
drop policy if exists "team read"   on public.records;
drop policy if exists "team insert" on public.records;
drop policy if exists "team update" on public.records;
drop policy if exists "team delete" on public.records;
drop policy if exists "role read"   on public.records;
drop policy if exists "role insert" on public.records;
drop policy if exists "role update" on public.records;
drop policy if exists "role delete" on public.records;

create policy "role read" on public.records for select to authenticated
  using (public.my_role() = 'admin'
      or (public.my_role() = 'noc' and (public.noc_collection(collection) or public.noc_readonly(collection))));
create policy "role insert" on public.records for insert to authenticated
  with check (public.my_role() = 'admin'
      or (public.my_role() = 'noc' and public.noc_collection(collection)));
create policy "role update" on public.records for update to authenticated
  using (public.my_role() = 'admin'
      or (public.my_role() = 'noc' and public.noc_collection(collection)))
  with check (public.my_role() = 'admin'
      or (public.my_role() = 'noc' and public.noc_collection(collection)));
create policy "role delete" on public.records for delete to authenticated
  using (public.my_role() = 'admin'
      or (public.my_role() = 'noc' and public.noc_collection(collection)));

-- To check the result, run:  select data->>'email' as email, data->>'role' as role from public.records where collection = 'userRoles';
