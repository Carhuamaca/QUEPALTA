-- Que Palta 3.0 · Supabase schema
-- Run this complete file in Supabase SQL Editor as the project owner.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Explorador' check (char_length(display_name) between 1 and 24),
  username text unique,
  program text not null default '',
  bio text not null default '' check (char_length(bio) <= 180),
  avatar_key text not null default '🥑',
  discoverable boolean not null default false,
  xp integer not null default 0 check (xp >= 0),
  coins integer not null default 0 check (coins >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  granted_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.admin_users where user_id = auth.uid()); $$;
grant execute on function public.is_admin() to authenticated;

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = public
as $$ begin new.updated_at = now(); return new; end; $$;
drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at before update on public.profiles
for each row execute function public.touch_updated_at();

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id, display_name, avatar_key)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'display_name',''),'Explorador'),
    coalesce(nullif(new.raw_user_meta_data->>'avatar_key',''),'🥑')
  ) on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created_quepalta on auth.users;
create trigger on_auth_user_created_quepalta after insert on auth.users
for each row execute function public.handle_new_user();

create table if not exists public.missions (
  id text primary key,
  title text not null check (char_length(title) between 2 and 70),
  description text not null check (char_length(description) <= 500),
  category text not null default 'Social',
  difficulty text not null default 'Suave' check (difficulty in ('Suave','Medio','Reto')),
  xp integer not null default 50 check (xp between 0 and 500),
  coins integer not null default 10 check (coins between 0 and 200),
  estimated_minutes integer not null default 8 check (estimated_minutes between 1 and 240),
  emoji text not null default '🌱',
  location text not null default 'Por definir',
  steps jsonb not null default '[]'::jsonb,
  tip text not null default '',
  qr_required boolean not null default false,
  active boolean not null default true,
  sort_order integer not null default 100,
  created_at timestamptz not null default now()
);

create table if not exists public.mission_completions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  mission_id text not null references public.missions(id) on delete cascade,
  completion_method text not null check (completion_method in ('self_check','qr')),
  completed_at timestamptz not null default now(),
  unique(user_id, mission_id)
);

create or replace function public.grant_mission_rewards()
returns trigger language plpgsql security definer set search_path = public
as $$
declare m public.missions%rowtype;
begin
  select * into m from public.missions where id = new.mission_id;
  update public.profiles
    set xp = xp + m.xp, coins = coins + m.coins
    where id = new.user_id;
  return new;
end;
$$;
drop trigger if exists mission_completion_rewards on public.mission_completions;
create trigger mission_completion_rewards after insert on public.mission_completions
for each row execute function public.grant_mission_rewards();

create table if not exists public.qr_challenges (
  id uuid primary key default gen_random_uuid(),
  mission_id text not null references public.missions(id) on delete cascade,
  token_hash text not null unique,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  active boolean not null default true
);

create or replace function public.create_mission_qr(p_mission_id text, p_expires_minutes integer default 10080)
returns text language plpgsql security definer set search_path = public, extensions
as $$
declare token text; m public.missions%rowtype;
begin
  if not public.is_admin() then raise exception 'Solo administradores pueden crear códigos QR.'; end if;
  select * into m from public.missions where id = p_mission_id and active = true;
  if not found then raise exception 'La misión no existe o está inactiva.'; end if;
  if m.qr_required is false then raise exception 'La misión no requiere QR.'; end if;
  token := 'QP3-' || encode(extensions.gen_random_bytes(32),'hex');
  insert into public.qr_challenges(mission_id,token_hash,created_by,expires_at)
  values (p_mission_id, encode(extensions.digest(token,'sha256'),'hex'), auth.uid(), now() + make_interval(mins => greatest(15,least(p_expires_minutes,43200))));
  return token;
end;
$$;
grant execute on function public.create_mission_qr(text,integer) to authenticated;

create or replace function public.verify_mission_qr(p_code text)
returns jsonb language plpgsql security definer set search_path = public, extensions
as $$
declare q public.qr_challenges%rowtype; m public.missions%rowtype; inserted_id uuid;
begin
  if auth.uid() is null then raise exception 'Inicia sesión para validar este QR.'; end if;
  select * into q from public.qr_challenges
    where token_hash = encode(extensions.digest(trim(p_code),'sha256'),'hex')
      and active = true and expires_at > now()
    order by created_at desc limit 1;
  if not found then raise exception 'El código QR no existe o ha caducado.'; end if;
  select * into m from public.missions where id = q.mission_id and active = true and qr_required = true;
  if not found then raise exception 'La misión vinculada ya no está disponible.'; end if;
  insert into public.mission_completions(user_id,mission_id,completion_method)
  values(auth.uid(),m.id,'qr')
  on conflict(user_id,mission_id) do nothing
  returning id into inserted_id;
  if inserted_id is null then raise exception 'Ya completaste esta misión.'; end if;
  return jsonb_build_object('mission_id',m.id,'title',m.title,'xp',m.xp,'coins',m.coins,'completed',true);
end;
$$;
grant execute on function public.verify_mission_qr(text) to authenticated;

create table if not exists public.teams (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 45),
  description text not null default '' check (char_length(description) <= 180),
  category text not null default 'General',
  capacity integer not null default 20 check (capacity between 2 and 40),
  creator_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.team_members (
  team_id uuid not null references public.teams(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','member')),
  joined_at timestamptz not null default now(),
  primary key(team_id,user_id)
);

create or replace function public.check_team_capacity()
returns trigger language plpgsql security definer set search_path = public
as $$
declare cap integer; member_count integer;
begin
  select capacity into cap from public.teams where id = new.team_id and is_active = true;
  if cap is null then raise exception 'El grupo ya no está disponible.'; end if;
  select count(*) into member_count from public.team_members where team_id = new.team_id;
  if member_count >= cap then raise exception 'Este grupo ya alcanzó su capacidad.'; end if;
  if exists(select 1 from public.blocks b where b.owner_id = new.user_id and b.blocked_user_id = (select creator_id from public.teams where id = new.team_id)) then
    raise exception 'No puedes unirte a este grupo por una restricción de bloqueo.';
  end if;
  return new;
end;
$$;
drop trigger if exists team_capacity_check on public.team_members;
create trigger team_capacity_check before insert on public.team_members
for each row execute function public.check_team_capacity();

create or replace function public.add_team_creator()
returns trigger language plpgsql security definer set search_path = public
as $$ begin
  insert into public.team_members(team_id,user_id,role) values(new.id,new.creator_id,'owner')
  on conflict(team_id,user_id) do nothing;
  return new;
end; $$;
drop trigger if exists team_creator_membership on public.teams;
create trigger team_creator_membership after insert on public.teams
for each row execute function public.add_team_creator();

create table if not exists public.blocks (
  owner_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  blocked_user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(owner_id,blocked_user_id),
  check(owner_id <> blocked_user_id)
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  target_type text not null check(target_type in ('user','team')),
  target_id text not null,
  reason text not null,
  details text not null default '' check(char_length(details) <= 500),
  status text not null default 'open' check(status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.admin_users enable row level security;
alter table public.missions enable row level security;
alter table public.mission_completions enable row level security;
alter table public.qr_challenges enable row level security;
alter table public.teams enable row level security;
alter table public.team_members enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;

drop policy if exists "profile_read_self_or_discoverable" on public.profiles;
create policy "profile_read_self_or_discoverable" on public.profiles for select to authenticated
using (id = auth.uid() or discoverable = true);
drop policy if exists "profile_update_own" on public.profiles;
create policy "profile_update_own" on public.profiles for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());
revoke update on public.profiles from authenticated;
grant update(display_name, program, bio, avatar_key, discoverable) on public.profiles to authenticated;

drop policy if exists "admin_read_self" on public.admin_users;
create policy "admin_read_self" on public.admin_users for select to authenticated using(user_id = auth.uid());

drop policy if exists "missions_read_active" on public.missions;
create policy "missions_read_active" on public.missions for select to authenticated using(active = true or public.is_admin());
drop policy if exists "missions_admin_insert" on public.missions;
create policy "missions_admin_insert" on public.missions for insert to authenticated with check(public.is_admin());
drop policy if exists "missions_admin_update" on public.missions;
create policy "missions_admin_update" on public.missions for update to authenticated using(public.is_admin()) with check(public.is_admin());
drop policy if exists "missions_admin_delete" on public.missions;
create policy "missions_admin_delete" on public.missions for delete to authenticated using(public.is_admin());

drop policy if exists "completions_read_own" on public.mission_completions;
create policy "completions_read_own" on public.mission_completions for select to authenticated using(user_id = auth.uid());
drop policy if exists "completions_self_check_only" on public.mission_completions;
create policy "completions_self_check_only" on public.mission_completions for insert to authenticated
with check (
  user_id = auth.uid()
  and completion_method = 'self_check'
  and exists(select 1 from public.missions m where m.id = mission_id and m.active = true and m.qr_required = false)
);

drop policy if exists "qr_admin_only" on public.qr_challenges;
create policy "qr_admin_only" on public.qr_challenges for select to authenticated using(public.is_admin());

drop policy if exists "teams_read_active" on public.teams;
create policy "teams_read_active" on public.teams for select to authenticated using(is_active = true or creator_id = auth.uid() or public.is_admin());
drop policy if exists "teams_create_own" on public.teams;
create policy "teams_create_own" on public.teams for insert to authenticated with check(creator_id = auth.uid());
drop policy if exists "teams_update_owner" on public.teams;
create policy "teams_update_owner" on public.teams for update to authenticated using(creator_id = auth.uid() or public.is_admin()) with check(creator_id = auth.uid() or public.is_admin());
drop policy if exists "teams_delete_owner" on public.teams;
create policy "teams_delete_owner" on public.teams for delete to authenticated using(creator_id = auth.uid() or public.is_admin());

drop policy if exists "members_read_self_or_owner" on public.team_members;
create policy "members_read_self_or_owner" on public.team_members for select to authenticated
using(user_id = auth.uid() or exists(select 1 from public.teams t where t.id = team_id and t.creator_id = auth.uid()) or public.is_admin());
drop policy if exists "members_join_self" on public.team_members;
create policy "members_join_self" on public.team_members for insert to authenticated with check(user_id = auth.uid());
drop policy if exists "members_leave_self" on public.team_members;
create policy "members_leave_self" on public.team_members for delete to authenticated using(user_id = auth.uid() or public.is_admin());

drop policy if exists "blocks_read_own" on public.blocks;
create policy "blocks_read_own" on public.blocks for select to authenticated using(owner_id = auth.uid());
drop policy if exists "blocks_create_own" on public.blocks;
create policy "blocks_create_own" on public.blocks for insert to authenticated with check(owner_id = auth.uid());
drop policy if exists "blocks_delete_own" on public.blocks;
create policy "blocks_delete_own" on public.blocks for delete to authenticated using(owner_id = auth.uid());

drop policy if exists "reports_create_own" on public.reports;
create policy "reports_create_own" on public.reports for insert to authenticated with check(reporter_id = auth.uid());
drop policy if exists "reports_read_own_or_admin" on public.reports;
create policy "reports_read_own_or_admin" on public.reports for select to authenticated using(reporter_id = auth.uid() or public.is_admin());
drop policy if exists "reports_admin_update" on public.reports;
create policy "reports_admin_update" on public.reports for update to authenticated using(public.is_admin()) with check(public.is_admin());

grant select on public.profiles, public.missions, public.mission_completions, public.teams, public.team_members to authenticated;
grant insert on public.mission_completions, public.teams, public.team_members, public.reports, public.blocks to authenticated;
grant delete on public.team_members, public.blocks to authenticated;
grant select, insert, update, delete on public.missions to authenticated;
grant select, insert, update, delete on public.teams to authenticated;
grant select, insert on public.reports to authenticated;

insert into public.missions(id,title,description,category,difficulty,xp,coins,estimated_minutes,emoji,location,steps,tip,qr_required,sort_order)
values
('QP-01','Rompe el hielo','Saluda a alguien de tu clase que todavía no conozcas. Un hola y una sonrisa ya cuentan.','Social','Suave',60,15,5,'👋','Rotonda · estar de alumnos','["Acércate cuando haya un momento tranquilo.","Preséntate con tu nombre.","Pregunta cómo le va en el primer ciclo."]','No busques una conversación perfecta. Solo empieza.',false,1),
('QP-02','Explora el campus','Encuentra la biblioteca y reconoce dónde puedes estudiar, descansar o pedir orientación.','Exploración','Suave',50,12,7,'🧭','Biblioteca · Pabellón I','["Abre el plano oficial del campus.","Ubica el Pabellón I.","Identifica la entrada a la biblioteca."]','Conocer el campus también ayuda a sentirte parte de él.',true,2),
('QP-03','Pregunta sin miedo','Haz una pregunta sencilla a un compañero sobre una clase, un trabajo o un horario.','Social','Medio',75,18,5,'💬','Aulas','["Elige una duda real y concreta.","Pregúntale a alguien de tu sección.","Agradece la respuesta."]','Pedir ayuda también es una forma de aprender.',false,3),
('QP-04','Modo equipo','Propón una pequeña actividad o intercambio de ideas con alguien fuera de tu grupo habitual.','Colaboración','Medio',90,22,10,'🤝','Rotonda · estar de alumnos','["Busca a alguien con quien aún no trabajaste.","Propón revisar una idea o ejercicio.","Escuchen una propuesta de cada uno."]','La colaboración empieza con una invitación sencilla.',false,4),
('QP-05','Una nueva pata','Conversa unos minutos con alguien nuevo y encuentra un interés en común.','Social','Reto',120,30,10,'🌱','Cafetería · Pabellón L','["Inicia con una pregunta abierta.","Escucha con atención y comparte algo tuyo.","Despídete con naturalidad."]','Cada persona tiene su propio ritmo para conectar.',false,5),
('QP-06','Tu lugar seguro','Encuentra un espacio tranquilo del campus donde puedas hacer una pausa entre clases.','Bienestar','Suave',55,12,5,'🌤️','Jardines y áreas verdes','["Elige un lugar permitido y seguro.","Respira con calma durante un minuto.","Guarda el lugar para otro día."]','Tomarte un descanso también forma parte de adaptarte.',false,6),
('QP-07','Pide una orientación','Identifica dónde acudir cuando necesites orientación académica o información sobre servicios universitarios.','Exploración','Medio',70,16,8,'🧑‍🏫','Servicios Universitarios · Pabellón J','["Ubica el Pabellón J en el plano oficial.","Identifica el área de Servicios Universitarios.","Anota el canal oficial de atención."]','No tienes que resolver todas tus dudas por tu cuenta.',true,7),
('QP-08','Invita a estudiar','Invita a un compañero a repasar un tema o comparar apuntes antes de una clase.','Colaboración','Medio',85,20,10,'📚','Biblioteca · Pabellón I','["Elige un tema concreto.","Propón estudiar durante un bloque corto.","Compartan una idea que cada uno entendió."]','Una sesión breve puede ayudar a ambos.',false,8),
('QP-09','Descubre una actividad','Investiga una actividad, taller o servicio extracurricular que te interese.','Exploración','Reto',100,24,10,'🎯','Informes y servicios universitarios','["Busca información en canales oficiales de UPC.","Elige una actividad que te llame la atención.","Anota cómo participar."]','La integración también ocurre fuera del salón.',false,9),
('QP-10','Agradece y conecta','Reconoce algo útil que haya hecho un compañero y díselo de manera sincera.','Social','Reto',110,26,5,'💚','En un espacio compartido','["Piensa en una ayuda que recibiste.","Acércate cuando la persona esté disponible.","Da las gracias con tus propias palabras."]','Los vínculos crecen con pequeños gestos reales.',false,10)
on conflict(id) do update set title=excluded.title,description=excluded.description,category=excluded.category,difficulty=excluded.difficulty,xp=excluded.xp,coins=excluded.coins,estimated_minutes=excluded.estimated_minutes,emoji=excluded.emoji,location=excluded.location,steps=excluded.steps,tip=excluded.tip,qr_required=excluded.qr_required,sort_order=excluded.sort_order,active=true;
