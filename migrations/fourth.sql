create table public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role text not null check (role in ('volunteer', 'coordinator', 'admin')),
  created_at timestamptz not null default now()
);