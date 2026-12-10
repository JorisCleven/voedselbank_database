alter table public.users
  add column auth_id uuid unique references auth.users(id) on delete cascade;

alter table public.users enable row level security;

create policy "Users can read their own row"
  on public.users for select
  to authenticated
  using ((select auth.uid()) = auth_id);

create policy "Users can update their own row"
  on public.users for update
  to authenticated
  using ((select auth.uid()) = auth_id)
  with check ((select auth.uid()) = auth_id);