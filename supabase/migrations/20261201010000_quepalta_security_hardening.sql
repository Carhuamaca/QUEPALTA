-- Que Palta security hardening migration
-- Apply after 20261201000000_quepalta.sql.

-- Helper functions use a fixed search_path and SECURITY DEFINER so RLS can
-- evaluate block relationships without exposing the blocks table.
create or replace function public.is_blocked_pair(p_user_a uuid, p_user_b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.blocks b
    where (b.owner_id = p_user_a and b.blocked_user_id = p_user_b)
       or (b.owner_id = p_user_b and b.blocked_user_id = p_user_a)
  );
$$;

revoke all on function public.is_blocked_pair(uuid, uuid) from public;

-- Expose only the final visibility decision for a real team id, never the
-- raw blocked-pair predicate.
create or replace function public.can_view_team(p_team_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$  select exists (
    select 1
    from public.teams t
    where t.id = p_team_id
      and (
        t.creator_id = auth.uid()
        or public.is_admin()
        or (
          t.is_active = true
          and not public.is_blocked_pair(t.creator_id, auth.uid())
        )
      )
  );
$$;

revoke all on function public.can_view_team(uuid) from public;
grant execute on function public.can_view_team(uuid) to authenticated;

create or replace function public.can_view_profile(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_profile_id = auth.uid()
    or (
      exists (
        select 1
        from public.profiles p
        where p.id = p_profile_id
          and p.discoverable = true
      )
      and not public.is_blocked_pair(auth.uid(), p_profile_id)
    );
$$;

revoke all on function public.can_view_profile(uuid) from public;
grant execute on function public.can_view_profile(uuid) to authenticated;

drop policy if exists "profile_read_self_or_discoverable" on public.profiles;
create policy "profile_read_self_or_discoverable"
on public.profiles
for select
to authenticated
using (public.can_view_profile(id));

-- Hide active groups from either side of a block relationship.
drop policy if exists "teams_read_active" on public.teams;
create policy "teams_read_active"
on public.teams
for select
to authenticated
using (public.can_view_team(id));

-- Prevent members from assigning themselves the owner role through the REST API.
drop policy if exists "members_join_self" on public.team_members;
create policy "members_join_self"
on public.team_members
for insert
to authenticated
with check (user_id = auth.uid() and role = 'member');

-- Serialize membership inserts per team and enforce blocks in both directions.
create or replace function public.check_team_capacity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  cap integer;
  member_count integer;
  team_creator uuid;
begin
  select capacity, creator_id
    into cap, team_creator
    from public.teams
    where id = new.team_id and is_active = true
    for update;

  if cap is null then
    raise exception 'El grupo ya no está disponible.';
  end if;

  select count(*)
    into member_count
    from public.team_members
    where team_id = new.team_id;

  if member_count >= cap then
    raise exception 'Este grupo ya alcanzó su capacidad.';
  end if;

  if public.is_blocked_pair(new.user_id, team_creator) then
    raise exception 'No puedes unirte a este grupo por una restricción de bloqueo.';
  end if;

  return new;
end;
$$;

drop trigger if exists team_capacity_check on public.team_members;
create trigger team_capacity_check
before insert on public.team_members
for each row
execute function public.check_team_capacity();

-- Backfill a profile if users already existed before the first migration ran.
insert into public.profiles(id, display_name, avatar_key)
select
  u.id,
  coalesce(nullif(u.raw_user_meta_data->>'display_name',''), 'Explorador'),
  coalesce(nullif(u.raw_user_meta_data->>'avatar_key',''), '🥑')
from auth.users u
on conflict (id) do nothing;
