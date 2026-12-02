-- Que Palta: require started missions, step evidence and elapsed time before rewards.
create table if not exists public.mission_attempts (
  user_id uuid not null references public.profiles(id) on delete cascade,
  mission_id text not null references public.missions(id) on delete cascade,
  started_at timestamptz not null default now(),
  evidence text[] not null default '{}'::text[],
  completed_at timestamptz,
  primary key (user_id, mission_id)
);
alter table public.mission_attempts enable row level security;
drop policy if exists "mission_attempts_read_own" on public.mission_attempts;
create policy "mission_attempts_read_own" on public.mission_attempts for select to authenticated
using (user_id = (select auth.uid()));
revoke all on public.mission_attempts from anon, authenticated;
grant select on public.mission_attempts to authenticated;
drop policy if exists "completions_self_check_only" on public.mission_completions;
revoke insert on public.mission_completions from anon, authenticated;

create or replace function public.start_mission(p_mission_id text)
returns jsonb language plpgsql security definer set search_path = public
as $$
declare m public.missions%rowtype; a public.mission_attempts%rowtype;
begin
 if (select auth.uid()) is null then raise exception 'Inicia sesión para comenzar una misión.'; end if;
 select * into m from public.missions where id=p_mission_id and active=true;
 if not found then raise exception 'La misión no existe o está inactiva.'; end if;
 if exists(select 1 from public.mission_completions where user_id=(select auth.uid()) and mission_id=p_mission_id) then raise exception 'Esta misión ya está completada.'; end if;
 select * into a from public.mission_attempts where user_id=(select auth.uid()) and mission_id=p_mission_id for update;
 if found then
   if a.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;
   if a.started_at > now()-interval '12 hours' then return jsonb_build_object('started_at',a.started_at,'evidence',a.evidence); end if;
   update public.mission_attempts set started_at=now(),evidence='{}'::text[],completed_at=null
   where user_id=(select auth.uid()) and mission_id=p_mission_id returning * into a;
 else
   insert into public.mission_attempts(user_id,mission_id) values((select auth.uid()),p_mission_id) returning * into a;
 end if;
 return jsonb_build_object('started_at',a.started_at,'evidence',a.evidence);
end $$;
revoke all on function public.start_mission(text) from public,anon,authenticated;
grant execute on function public.start_mission(text) to authenticated;

create or replace function public.save_mission_evidence(p_mission_id text,p_evidence text[])
returns jsonb language plpgsql security definer set search_path = public
as $$
declare m public.missions%rowtype; a public.mission_attempts%rowtype; expected_steps integer;
begin
 if (select auth.uid()) is null then raise exception 'Inicia sesión para guardar la evidencia.'; end if;
 select * into m from public.missions where id=p_mission_id and active=true;
 if not found then raise exception 'La misión no existe o está inactiva.'; end if;
 expected_steps:=jsonb_array_length(coalesce(m.steps,'[]'::jsonb));
 if expected_steps<1 or coalesce(cardinality(p_evidence),0)<>expected_steps then raise exception 'Debes registrar una evidencia para cada uno de los % pasos.',expected_steps; end if;
 if exists(select 1 from unnest(p_evidence) as e where char_length(btrim(e))<8 or char_length(btrim(e))>350) then raise exception 'Cada evidencia debe tener entre 8 y 350 caracteres.'; end if;
 select * into a from public.mission_attempts where user_id=(select auth.uid()) and mission_id=p_mission_id for update;
 if not found then raise exception 'Primero debes iniciar esta misión.'; end if;
 if a.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;
 update public.mission_attempts set evidence=p_evidence where user_id=(select auth.uid()) and mission_id=p_mission_id;
 return jsonb_build_object('saved',true,'step_count',expected_steps);
end $$;
revoke all on function public.save_mission_evidence(text,text[]) from public,anon,authenticated;
grant execute on function public.save_mission_evidence(text,text[]) to authenticated;

create or replace function public.complete_mission_self_check(p_mission_id text)
returns jsonb language plpgsql security definer set search_path = public
as $$
declare m public.missions%rowtype; a public.mission_attempts%rowtype; inserted_id uuid; expected_steps integer; required_seconds integer;
begin
 if (select auth.uid()) is null then raise exception 'Inicia sesión para registrar tu misión.'; end if;
 select * into m from public.missions where id=p_mission_id and active=true;
 if not found then raise exception 'La misión no existe o está inactiva.'; end if;
 if m.qr_required then raise exception 'Esta misión requiere validar el QR oficial de su estación.'; end if;
 select * into a from public.mission_attempts where user_id=(select auth.uid()) and mission_id=p_mission_id for update;
 if not found then raise exception 'Primero debes iniciar esta misión.'; end if;
 if a.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;
 expected_steps:=jsonb_array_length(coalesce(m.steps,'[]'::jsonb));
 if expected_steps<1 or coalesce(cardinality(a.evidence),0)<>expected_steps
   or exists(select 1 from unnest(a.evidence) as e where char_length(btrim(e))<8 or char_length(btrim(e))>350) then
   raise exception 'Primero registra una evidencia válida para cada paso.';
 end if;
 required_seconds:=greatest(60,m.estimated_minutes*60);
 if extract(epoch from (now()-a.started_at))<required_seconds then
   raise exception 'Aún no ha transcurrido el tiempo mínimo de % minutos para esta misión.',m.estimated_minutes;
 end if;
 insert into public.mission_completions(user_id,mission_id,completion_method)
 values((select auth.uid()),m.id,'self_check') on conflict(user_id,mission_id) do nothing returning id into inserted_id;
 if inserted_id is null then raise exception 'Esta misión ya fue completada.'; end if;
 update public.mission_attempts set completed_at=now() where user_id=(select auth.uid()) and mission_id=p_mission_id;
 return jsonb_build_object('mission_id',m.id,'title',m.title,'xp',m.xp,'coins',m.coins,'completed',true);
end $$;
revoke all on function public.complete_mission_self_check(text) from public,anon,authenticated;
grant execute on function public.complete_mission_self_check(text) to authenticated;

create or replace function public.verify_mission_qr(p_code text)
returns jsonb language plpgsql security definer set search_path = public,extensions
as $$
declare q public.qr_challenges%rowtype; m public.missions%rowtype; a public.mission_attempts%rowtype; inserted_id uuid; expected_steps integer; required_seconds integer;
begin
 if (select auth.uid()) is null then raise exception 'Inicia sesión para validar este QR.'; end if;
 select * into q from public.qr_challenges
 where token_hash=encode(extensions.digest(trim(p_code),'sha256'),'hex') and active=true and expires_at>now()
 order by created_at desc limit 1 for update;
 if not found then raise exception 'El código QR no existe o ha caducado.'; end if;
 select * into m from public.missions where id=q.mission_id and active=true and qr_required=true;
 if not found then raise exception 'La misión vinculada ya no está disponible.'; end if;
 select * into a from public.mission_attempts where user_id=(select auth.uid()) and mission_id=m.id for update;
 if not found then raise exception 'Primero debes iniciar la misión y realizar sus pasos.'; end if;
 if a.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;
 expected_steps:=jsonb_array_length(coalesce(m.steps,'[]'::jsonb));
 if expected_steps<1 or coalesce(cardinality(a.evidence),0)<>expected_steps
   or exists(select 1 from unnest(a.evidence) as e where char_length(btrim(e))<8 or char_length(btrim(e))>350) then
   raise exception 'Guarda una evidencia válida para cada paso antes de escanear el QR.';
 end if;
 required_seconds:=greatest(60,m.estimated_minutes*60);
 if extract(epoch from (now()-a.started_at))<required_seconds then
   raise exception 'Aún no ha transcurrido el tiempo mínimo de % minutos.',m.estimated_minutes;
 end if;
 insert into public.mission_completions(user_id,mission_id,completion_method)
 values((select auth.uid()),m.id,'qr') on conflict(user_id,mission_id) do nothing returning id into inserted_id;
 if inserted_id is null then raise exception 'Ya completaste esta misión.'; end if;
 update public.mission_attempts set completed_at=now() where user_id=(select auth.uid()) and mission_id=m.id;
 return jsonb_build_object('mission_id',m.id,'title',m.title,'xp',m.xp,'coins',m.coins,'completed',true);
end $$;
revoke all on function public.verify_mission_qr(text) from public,anon,authenticated;
grant execute on function public.verify_mission_qr(text) to authenticated;
