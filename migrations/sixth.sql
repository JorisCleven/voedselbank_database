revoke update on public.users from anon, authenticated;

grant update (first_name, last_name, mail_address, address, last_activity)
  on public.users to authenticated;

revoke update (last_activity) on public.users from authenticated;