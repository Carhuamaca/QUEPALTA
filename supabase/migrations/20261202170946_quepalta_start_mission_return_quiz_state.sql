CREATE OR REPLACE FUNCTION public.start_mission(p_mission_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m public.missions%rowtype; a public.mission_attempts%rowtype;
begin
 if (select auth.uid()) is null then raise exception 'Inicia sesión para comenzar una misión.'; end if;
 select * into m from public.missions where id=p_mission_id and active=true;
 if not found then raise exception 'La misión no existe o está inactiva.'; end if;
 if exists(select 1 from public.mission_completions where user_id=(select auth.uid()) and mission_id=p_mission_id) then raise exception 'Esta misión ya está completada.'; end if;
 select * into a from public.mission_attempts where user_id=(select auth.uid()) and mission_id=p_mission_id for update;
 if found then
   if a.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;
   if a.started_at > now()-interval '12 hours' then
     return jsonb_build_object('started_at',a.started_at,'evidence',a.evidence,'quiz_passed',a.quiz_passed);
   end if;
   update public.mission_attempts set started_at=now(),evidence='{}'::text[],quiz_passed=false,completed_at=null
   where user_id=(select auth.uid()) and mission_id=p_mission_id returning * into a;
 else
   insert into public.mission_attempts(user_id,mission_id) values((select auth.uid()),p_mission_id) returning * into a;
 end if;
 return jsonb_build_object('started_at',a.started_at,'evidence',a.evidence,'quiz_passed',a.quiz_passed);
end $function$

revoke all on function public.start_mission(text) from public,anon,authenticated;
grant execute on function public.start_mission(text) to authenticated;
