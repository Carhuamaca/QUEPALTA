-- Server-graded three-question comprehension tests for Que Palta missions.
create schema if not exists private;
revoke all on schema private from public,anon,authenticated;
alter table public.mission_attempts add column if not exists quiz_passed boolean not null default false;
create table if not exists public.mission_checks (
 mission_id text not null references public.missions(id) on delete cascade,
 question_index smallint not null check (question_index between 1 and 10),
 prompt text not null check (char_length(prompt) between 8 and 300),
 options text[] not null check (cardinality(options) between 2 and 5),
 primary key (mission_id,question_index)
);
alter table public.mission_checks enable row level security;
drop policy if exists "mission_checks_read_active" on public.mission_checks;
create policy "mission_checks_read_active" on public.mission_checks for select to authenticated
using (exists(select 1 from public.missions m where m.id=mission_id and m.active=true));
grant select on public.mission_checks to authenticated;
revoke insert,update,delete on public.mission_checks from anon,authenticated;
create table if not exists private.mission_check_keys (
 mission_id text not null,
 question_index smallint not null,
 correct_option smallint not null,
 primary key(mission_id,question_index),
 foreign key(mission_id,question_index) references public.mission_checks(mission_id,question_index) on delete cascade
);
revoke all on private.mission_check_keys from public,anon,authenticated;
insert into public.mission_checks(mission_id,question_index,prompt,options) values
('QP-01',1,'Si tu compañero responde poco y parece incómodo, ¿qué haces?',ARRAY['Insistes hasta que hable','Respetas su espacio y cierras la conversación con amabilidad','Le preguntas por asuntos personales']::text[]),
('QP-01',2,'¿Cuál es una buena forma de iniciar el saludo?',ARRAY['Hola, soy [tu nombre]. ¿Cómo te fue hoy?','¿Por qué nunca hablas?','Dime todo sobre tu vida']::text[]),
('QP-01',3,'¿Qué cuenta como un primer paso para romper el hielo?',ARRAY['Obligar a alguien a quedarse','Pedir su número inmediatamente','Saludar con respeto y escuchar su respuesta']::text[]),
('QP-02',1,'Antes de ir a un pabellón que no conoces, ¿qué conviene hacer?',ARRAY['Entrar a cualquier puerta','Consultar el plano oficial y confirmar la ubicación','Seguir a cualquier persona sin preguntar']::text[]),
('QP-02',2,'Si no encuentras la biblioteca donde indica el plano, ¿qué haces?',ARRAY['Preguntas al personal o a un canal oficial','Entras a zonas restringidas','Asumes que el plano no sirve']::text[]),
('QP-02',3,'¿Qué debes identificar al explorar el campus?',ARRAY['Solo lugares para tomar fotos','Áreas permitidas para estudiar, descansar y pedir orientación','Oficinas privadas a las que no tienes acceso']::text[]),
('QP-03',1,'¿Cómo formularías una pregunta a un compañero?',ARRAY['Con una duda concreta sobre la clase o el trabajo','Exigiendo que te pase su tarea','Preguntando algo íntimo']::text[]),
('QP-03',2,'Si no entiende tu pregunta, ¿qué haces?',ARRAY['Te burlas','Repites la misma frase más fuerte','La explicas con calma y agradeces su tiempo']::text[]),
('QP-03',3,'¿Qué actitud ayuda a pedir orientación?',ARRAY['Escuchar la respuesta y aceptar que pueden no saberla','Exigir una respuesta inmediata','Insistir aunque la persona esté ocupada']::text[]),
('QP-04',1,'Antes de proponer una actividad en equipo, ¿qué corresponde?',ARRAY['Repartir tareas sin consultar','Preguntar si la otra persona tiene disponibilidad','Decidir todo por el grupo']::text[]),
('QP-04',2,'¿Cómo se construye una colaboración equilibrada?',ARRAY['Una sola persona hace todo','Solo se acepta la primera idea','Cada integrante aporta y escucha a los demás']::text[]),
('QP-04',3,'Si el equipo no está de acuerdo, ¿qué ayuda?',ARRAY['Escuchar razones y comparar opciones','Imponer tu opinión','Abandonar sin conversar']::text[]),
('QP-05',1,'¿Qué pregunta ayuda a iniciar una conversación sin invadir?',ARRAY['¿Cuál es tu contraseña?','¿Qué curso te está gustando más?','¿Cuánto dinero tienes?']::text[]),
('QP-05',2,'Si encuentran un interés en común, ¿qué haces?',ARRAY['Compartes algo relacionado y escuchas','Cambias de tema para hablar solo de ti','Pides información privada']::text[]),
('QP-05',3,'Si la otra persona no desea conversar, ¿qué haces?',ARRAY['La sigues insistiendo','Le reclamas','Respetas su decisión y te despides amablemente']::text[]),
('QP-06',1,'¿Cómo eliges un lugar para hacer una pausa?',ARRAY['En una zona permitida, tranquila y segura','En una salida de emergencia','En un área señalizada como restringida']::text[]),
('QP-06',2,'Durante tu pausa, ¿qué debes cuidar?',ARRAY['Bloquear el paso','Mantener libres las rutas y respetar a los demás','Dejar tus cosas en cualquier sitio']::text[]),
('QP-06',3,'Si necesitas ayuda mientras estás en el campus, ¿qué haces?',ARRAY['Te escondes','Ignoras el problema','Acudes a una persona o servicio universitario de orientación']::text[]),
('QP-07',1,'¿Dónde verificas información sobre servicios universitarios?',ARRAY['En canales oficiales o con el personal responsable','En rumores de redes sociales','En un mensaje anónimo']::text[]),
('QP-07',2,'Si no sabes qué oficina corresponde a tu consulta, ¿qué haces?',ARRAY['Inventas una respuesta','Pides orientación en un punto oficial de atención','Entras a cualquier oficina']::text[]),
('QP-07',3,'¿Qué conviene guardar después de pedir orientación?',ARRAY['El número personal de un desconocido','Un rumor','El canal oficial o los pasos que te indicaron']::text[]),
('QP-08',1,'¿Cómo organizas una sesión breve de estudio?',ARRAY['Eliges un tema concreto y acuerdas un tiempo','Estudias sin objetivo','Dejas que una persona haga todo']::text[]),
('QP-08',2,'¿Qué significa compartir apuntes de forma responsable?',ARRAY['Copiar sin entender','Intercambiar explicaciones y respetar las reglas académicas','Compartir respuestas de una evaluación en curso']::text[]),
('QP-08',3,'¿Cómo comprueban que ambos aprendieron?',ARRAY['Uno habla y el otro solo escucha','Memorizan sin conversar','Cada uno explica una idea con sus propias palabras']::text[]),
('QP-09',1,'¿Dónde investigas actividades y talleres universitarios?',ARRAY['En canales oficiales de la universidad','En enlaces desconocidos','En publicaciones sin fuente']::text[]),
('QP-09',2,'¿Cómo eliges una actividad adecuada?',ARRAY['Te inscribes sin leer nada','Revisas si coincide con tus intereses y disponibilidad','Aceptas aunque no quieras participar']::text[]),
('QP-09',3,'Después de encontrar una actividad, ¿qué dato registras?',ARRAY['Un rumor sobre el taller','El teléfono de cualquier estudiante','Los requisitos y el canal oficial de inscripción']::text[]),
('QP-10',1,'¿Cómo expresas un agradecimiento sincero?',ARRAY['Mencionas concretamente qué te ayudó','Exiges que te ayuden otra vez','Haces un comentario sarcástico']::text[]),
('QP-10',2,'¿Cuándo es mejor agradecer?',ARRAY['Cuando la persona no puede escucharte','En un momento apropiado y con respeto','Frente a todos para presionarla']::text[]),
('QP-10',3,'¿Qué esperas después de agradecer?',ARRAY['Que te deban un favor','Que te respondan de inmediato','Nada obligatorio: agradecer no exige reciprocidad']::text[])
on conflict (mission_id,question_index) do update set prompt=excluded.prompt,options=excluded.options;
insert into private.mission_check_keys(mission_id,question_index,correct_option) values
('QP-01',1,2),
('QP-01',2,1),
('QP-01',3,3),
('QP-02',1,2),
('QP-02',2,1),
('QP-02',3,2),
('QP-03',1,1),
('QP-03',2,3),
('QP-03',3,1),
('QP-04',1,2),
('QP-04',2,3),
('QP-04',3,1),
('QP-05',1,2),
('QP-05',2,1),
('QP-05',3,3),
('QP-06',1,1),
('QP-06',2,2),
('QP-06',3,3),
('QP-07',1,1),
('QP-07',2,2),
('QP-07',3,3),
('QP-08',1,1),
('QP-08',2,2),
('QP-08',3,3),
('QP-09',1,1),
('QP-09',2,2),
('QP-09',3,3),
('QP-10',1,1),
('QP-10',2,2),
('QP-10',3,3)
on conflict (mission_id,question_index) do update set correct_option=excluded.correct_option;
CREATE OR REPLACE FUNCTION public.get_mission_checks(p_mission_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare result jsonb;
begin
  if (select auth.uid()) is null then raise exception 'Inicia sesión para realizar la prueba.'; end if;
  if not exists(select 1 from public.missions where id=p_mission_id and active=true) then
    raise exception 'La misión no existe o está inactiva.';
  end if;
  select jsonb_build_object(
    'mission_id',p_mission_id,
    'questions',coalesce(jsonb_agg(jsonb_build_object(
      'question_index',c.question_index,'prompt',c.prompt,'options',c.options
    ) order by c.question_index),'[]'::jsonb)
  ) into result
  from public.mission_checks c where c.mission_id=p_mission_id;
  return result;
end;
$function$

revoke all on function public.get_mission_checks(text) from public,anon,authenticated;
grant execute on function public.get_mission_checks(text) to authenticated;
CREATE OR REPLACE FUNCTION public.submit_mission_check(p_mission_id text, p_answers smallint[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private'
AS $function$
declare
  expected integer;
  correct integer;
  attempt public.mission_attempts%rowtype;
begin
  if (select auth.uid()) is null then raise exception 'Inicia sesión para enviar la prueba.'; end if;

  select * into attempt from public.mission_attempts
  where user_id=(select auth.uid()) and mission_id=p_mission_id for update;
  if not found then raise exception 'Primero debes iniciar la misión.'; end if;
  if attempt.completed_at is not null then raise exception 'Esta misión ya está completada.'; end if;

  select count(*) into expected from public.mission_checks where mission_id=p_mission_id;
  if expected < 1 or coalesce(cardinality(p_answers),0)<>expected then
    raise exception 'Responde las % preguntas para validar la misión.',expected;
  end if;

  select count(*) into correct
  from private.mission_check_keys k
  join unnest(p_answers) with ordinality as a(answer,position)
    on a.position=k.question_index
  where k.mission_id=p_mission_id and a.answer=k.correct_option;

  if correct<>expected then
    update public.mission_attempts set quiz_passed=false
    where user_id=(select auth.uid()) and mission_id=p_mission_id;
    raise exception 'Obtuviste % de % respuestas correctas. Revisa los pasos e inténtalo otra vez.',correct,expected;
  end if;

  update public.mission_attempts set quiz_passed=true
  where user_id=(select auth.uid()) and mission_id=p_mission_id;

  return jsonb_build_object('passed',true,'correct',correct,'total',expected);
end;
$function$

revoke all on function public.submit_mission_check(text,smallint[]) from public,anon,authenticated;
grant execute on function public.submit_mission_check(text,smallint[]) to authenticated;
CREATE OR REPLACE FUNCTION public.complete_mission_self_check(p_mission_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
 if not a.quiz_passed then raise exception 'Primero debes aprobar la prueba de cierre de esta misión.'; end if;
 required_seconds:=greatest(60,m.estimated_minutes*60);
 if extract(epoch from (now()-a.started_at))<required_seconds then
   raise exception 'Aún no ha transcurrido el tiempo mínimo de % minutos para esta misión.',m.estimated_minutes;
 end if;
 insert into public.mission_completions(user_id,mission_id,completion_method)
 values((select auth.uid()),m.id,'self_check') on conflict(user_id,mission_id) do nothing returning id into inserted_id;
 if inserted_id is null then raise exception 'Esta misión ya fue completada.'; end if;
 update public.mission_attempts set completed_at=now() where user_id=(select auth.uid()) and mission_id=p_mission_id;
 return jsonb_build_object('mission_id',m.id,'title',m.title,'xp',m.xp,'coins',m.coins,'completed',true);
end $function$

revoke all on function public.complete_mission_self_check(text) from public,anon,authenticated;
grant execute on function public.complete_mission_self_check(text) to authenticated;
CREATE OR REPLACE FUNCTION public.verify_mission_qr(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'private'
AS $function$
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
 if not a.quiz_passed then raise exception 'Primero debes aprobar la prueba de cierre de esta misión.'; end if;
 required_seconds:=greatest(60,m.estimated_minutes*60);
 if extract(epoch from (now()-a.started_at))<required_seconds then
   raise exception 'Aún no ha transcurrido el tiempo mínimo de % minutos.',m.estimated_minutes;
 end if;
 insert into public.mission_completions(user_id,mission_id,completion_method)
 values((select auth.uid()),m.id,'qr') on conflict(user_id,mission_id) do nothing returning id into inserted_id;
 if inserted_id is null then raise exception 'Ya completaste esta misión.'; end if;
 update public.mission_attempts set completed_at=now() where user_id=(select auth.uid()) and mission_id=m.id;
 return jsonb_build_object('mission_id',m.id,'title',m.title,'xp',m.xp,'coins',m.coins,'completed',true);
end $function$

revoke all on function public.verify_mission_qr(text) from public,anon,authenticated;
grant execute on function public.verify_mission_qr(text) to authenticated;
