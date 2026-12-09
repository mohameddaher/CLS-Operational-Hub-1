-- CLS Operations Hub: let NOC users see and edit the Generator module.
-- Run this ONCE in Supabase: SQL Editor, New query, paste all, Run.
-- Only needed if you already ran supabase-roles.sql before this change.
-- It is safe to run twice. It does not touch any data or any user.
create or replace function public.noc_collection(c text) returns boolean
language sql immutable as $$
  select c = any (array['circuits','traffic','alarms','pfe','env','ups','rectifier','atsmdb',
    'cienaPorts','devicePorts','vlans','devices','ips','asns','prefixes','routerIps','incidents','manholes',
    'genLoad','fuel','filterChanges','filterOrders'])
$$;
