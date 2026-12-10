-- ============================================================
-- Diensten (shifts) en de koppeltabel met vrijwilligers (shiftUsers)
-- Vervangt de oude tabel "schedule"
-- ============================================================

-- Tabel "shifts": één rij per dienst.
-- id: bigint                → uniek nummer, wordt automatisch opgehoogd
-- title: text               → naam van de dienst, bijv. "Pakketten inpakken"
-- startTime / endTime: timestamptz → begin- en eindtijd, inclusief tijdzone
-- maxVolunteers: integer    → hoeveel vrijwilligers er nodig zijn (minimaal 1)
-- isOpen: boolean           → true = vrijwilligers kunnen zich nog aanmelden
-- notes: text               → optionele extra informatie
-- createdAt: timestamptz    → wanneer de dienst is aangemaakt
create table public.shifts (
  "id" bigint generated always as identity primary key,
  "title" text not null,
  "startTime" timestamptz not null,
  "endTime" timestamptz not null,
  "maxVolunteers" integer not null default 1 check ("maxVolunteers" >= 1),
  "isOpen" boolean not null default true,
  "notes" text,
  "createdAt" timestamptz not null default now(),

  -- Controle: een dienst moet eindigen ná het begin
  constraint "shiftsEndAfterStart" check ("endTime" > "startTime")
);

-- Koppeltabel "shiftUsers": welke vrijwilliger staat op welke dienst.
-- shiftId: bigint        → verwijst naar shifts.id
-- userId: integer        → verwijst naar users.id (zelfde type als users.id)
-- signedUpAt: timestamptz → wanneer de vrijwilliger zich heeft aangemeld
-- "on delete cascade": als een dienst of gebruiker wordt verwijderd,
-- verdwijnen de bijbehorende koppelingen automatisch mee.
create table public."shiftUsers" (
  "shiftId" bigint not null references public.shifts ("id") on delete cascade,
  "userId" integer not null references public.users ("id") on delete cascade,
  "signedUpAt" timestamptz not null default now(),

  -- Samengestelde primary key: iemand kan zich maar één keer per dienst aanmelden
  primary key ("shiftId", "userId")
);

-- Indexen voor snelle zoekopdrachten.
-- De primary key begint met shiftId, dus zoeken op dienst is al snel.
-- Voor "alle diensten van één vrijwilliger" is een aparte index op userId nodig.
create index "shiftUsersUserIdIdx" on public."shiftUsers" ("userId");

-- Gedeeltelijke index: alleen openstaande diensten, gesorteerd op starttijd.
-- Maakt het overzicht "waar kan ik me nog voor aanmelden?" snel.
create index "shiftsOpenStartTimeIdx" on public.shifts ("startTime") where "isOpen";

-- Row Level Security aanzetten.
-- Zonder policies kan alleen de service_role (je backend) de tabellen lezen en schrijven.
-- Policies voor ingelogde vrijwilligers voegen we toe zodra de inlog is gekoppeld.
alter table public.shifts enable row level security;
alter table public."shiftUsers" enable row level security;

-- Oude tabel verwijderen.
-- Pas uitvoeren als je zeker weet dat er geen data meer in staat die je nodig hebt!
-- drop table if exists public.schedule;