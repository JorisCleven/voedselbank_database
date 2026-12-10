
-- Schakel RLS in voor alle tabellen
alter table roles enable row level security;
alter table permissions enable row level security;
alter table role_permissions enable row level security;
alter table users enable row level security;
alter table schedule enable row level security;
alter table families enable row level security;
alter table allergies enable row level security;
alter table family_allergies enable row level security;
alter table food_types enable row level security;
alter table food_type_allergies enable row level security;
alter table donations enable row level security;
alter table food enable row level security;
alter table packages enable row level security;
alter table package_items enable row level security;

create policy "Publiek leesbaar" on roles for select using (true);
create policy "Publiek leesbaar" on permissions for select using (true);
create policy "Publiek leesbaar" on food_types for select using (true);
create policy "Publiek leesbaar" on allergies for select using (true);

create policy "Gebruiker ziet eigen schema"
on schedule for select
to authenticated
using ( (select auth.uid())::text = user_id::text );