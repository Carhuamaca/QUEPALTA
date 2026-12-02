-- Grant the Que Palta owner role only after the owner email is verified by Supabase Auth.
create or replace function public.provision_quepalta_owner_admin()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if lower(coalesce(new.email,'')) = lower('Vitochoelpapucrack@gmail.com')
     and new.email_confirmed_at is not null then
    insert into public.admin_users(user_id)
    values (new.id)
    on conflict (user_id) do nothing;
  elsif tg_op = 'UPDATE' then
    delete from public.admin_users
    where user_id = new.id
      and lower(coalesce(new.email,'')) <> lower('Vitochoelpapucrack@gmail.com');
  end if;
  return new;
end;
$$;

revoke all on function public.provision_quepalta_owner_admin() from public, anon, authenticated;

drop trigger if exists on_auth_user_verified_quepalta_owner on auth.users;
create trigger on_auth_user_verified_quepalta_owner
after insert or update of email, email_confirmed_at on auth.users
for each row execute function public.provision_quepalta_owner_admin();

insert into public.admin_users(user_id)
select id
from auth.users
where lower(coalesce(email,'')) = lower('Vitochoelpapucrack@gmail.com')
  and email_confirmed_at is not null
on conflict (user_id) do nothing;
