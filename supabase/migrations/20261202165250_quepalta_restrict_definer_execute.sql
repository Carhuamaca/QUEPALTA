-- Restrict SECURITY DEFINER trigger/helper functions to intended callers.
revoke execute on function public.add_team_creator() from public,anon,authenticated;
revoke execute on function public.check_team_capacity() from public,anon,authenticated;
revoke execute on function public.grant_mission_rewards() from public,anon,authenticated;
revoke execute on function public.handle_new_user() from public,anon,authenticated;
revoke execute on function public.is_blocked_pair(uuid,uuid) from public,anon,authenticated;
revoke execute on function public.is_admin() from public,anon,authenticated;
grant execute on function public.is_admin() to authenticated;
revoke execute on function public.can_view_profile(uuid) from public,anon,authenticated;
grant execute on function public.can_view_profile(uuid) to authenticated;
revoke execute on function public.can_view_team(uuid) from public,anon,authenticated;
grant execute on function public.can_view_team(uuid) to authenticated;
revoke execute on function public.create_mission_qr(text,integer) from public,anon,authenticated;
grant execute on function public.create_mission_qr(text,integer) to authenticated;
revoke execute on function public.verify_mission_qr(text) from public,anon,authenticated;
grant execute on function public.verify_mission_qr(text) to authenticated;
