-- ============================================================
-- Dummy data voor de voedselbank-database (Tech for Good)
--
-- Gebruik: plak dit hele script in de SQL Editor van Supabase en klik op "Run".
-- Het script gebruikt geen vaste id's. Koppelingen worden opgezocht via
-- unieke namen (rollen, allergieën, voedseltypes, e-mailadressen), zodat het
-- ook werkt als er al data in de tabellen staat.
--
-- Alles staat in één transactie: gaat er iets mis, dan wordt niets opgeslagen.
-- Alle gebruikers krijgen het testwachtwoord: Welkom123!
-- ============================================================

begin;

-- setseed(double precision): zet de willekeurige getallen vast,
-- zodat het script elke keer dezelfde "willekeurige" data maakt.
select setseed(0.42);

-- pgcrypto is nodig om wachtwoorden te hashen met bcrypt.
-- In Supabase staat deze extensie standaard in het schema "extensions".
create extension if not exists pgcrypto with schema extensions;

-- ------------------------------------------------------------
-- Optioneel: alle bestaande data leegmaken voordat je opnieuw seedt.
-- LET OP: dit verwijdert ALLE rijen in deze tabellen. Haal de "--" weg om te gebruiken.
-- ------------------------------------------------------------
-- truncate table "shiftUsers", shifts, package_items, packages, family_allergies,
--   families, food, donations, food_type_allergies, food_types, allergies,
--   users, role_permissions, permissions, roles restart identity cascade;


-- ============================================================
-- 1. Rollen en rechten
-- ============================================================

-- Tabel roles: name (varchar) is de technische naam, label (varchar) de leesbare naam.
insert into roles (name, label) values
  ('admin',        'Beheerder'),
  ('coordinator',  'Coördinator'),
  ('volunteer',    'Vrijwilliger'),
  ('intake',       'Intakemedewerker');

-- Tabel permissions: één rij per los recht dat aan rollen gekoppeld kan worden.
insert into permissions (name, label) values
  ('viewStock',        'Voorraad bekijken'),
  ('editStock',        'Voorraad aanpassen'),
  ('addDonations',     'Donaties invoeren'),
  ('viewFamilies',     'Gezinnen bekijken'),
  ('editFamilies',     'Gezinnen aanpassen'),
  ('viewAllergies',    'Allergieën van gezinnen bekijken'),
  ('createPackages',   'Pakketten samenstellen'),
  ('viewShifts',       'Diensten bekijken'),
  ('manageShifts',     'Diensten beheren'),
  ('manageUsers',      'Gebruikers beheren'),
  ('viewReports',      'Rapportages bekijken');

-- Koppeltabel role_permissions: welke rol welk recht heeft.
-- De beheerder (admin) krijgt automatisch alle rechten.
insert into role_permissions (role_id, permission_id)
select r.id, p.id
from roles r
cross join permissions p
where r.name = 'admin';

-- De overige rollen krijgen alleen de rechten die ze nodig hebben.
-- Elke regel is een paar van (roleName: text, permissionName: text).
insert into role_permissions (role_id, permission_id)
select r.id, p.id
from (values
  ('coordinator', 'viewStock'),
  ('coordinator', 'editStock'),
  ('coordinator', 'addDonations'),
  ('coordinator', 'viewFamilies'),
  ('coordinator', 'editFamilies'),
  ('coordinator', 'viewAllergies'),
  ('coordinator', 'createPackages'),
  ('coordinator', 'viewShifts'),
  ('coordinator', 'manageShifts'),
  ('coordinator', 'viewReports'),
  ('volunteer',   'viewStock'),
  ('volunteer',   'createPackages'),
  ('volunteer',   'viewAllergies'),
  ('volunteer',   'viewShifts'),
  ('intake',      'viewStock'),
  ('intake',      'addDonations'),
  ('intake',      'viewFamilies'),
  ('intake',      'editFamilies'),
  ('intake',      'viewAllergies'),
  ('intake',      'viewShifts')
) as rolePairs (roleName, permissionName)
join roles r on r.name = rolePairs.roleName
join permissions p on p.name = rolePairs.permissionName;


-- ============================================================
-- 2. Gebruikers (vrijwilligers en medewerkers)
-- ============================================================

-- Tabel users: 25 gebruikers met verschillende rollen.
-- password (varchar): bcrypt-hash van "Welkom123!" (nooit platte tekst opslaan!).
-- last_activity (timestamp): willekeurig moment in de afgelopen 30 dagen.
insert into users (first_name, last_name, mail_address, password, address, role_id, last_activity)
select
  u.firstName,
  u.lastName,
  lower(u.firstName || '.' || replace(u.lastName, ' ', '')) || '@voedselbank-test.nl',
  extensions.crypt('Welkom123!', extensions.gen_salt('bf')),
  u.address,
  (select id from roles where name = u.roleName),
  now() - (random() * interval '30 days')
from (values
  ('Anouk',    'de Vries',       'Stationsstraat 12, 5038 EA Tilburg',  'admin'),
  ('Bram',     'Jansen',         'Korvelseweg 88, 5025 JK Tilburg',     'coordinator'),
  ('Fatima',   'El Amrani',      'Ringbaan-West 210, 5041 LT Tilburg',  'coordinator'),
  ('Henk',     'van den Berg',   'Bredaseweg 301, 5037 LE Tilburg',     'coordinator'),
  ('Ingrid',   'Bakker',         'Goirkestraat 45, 5046 GC Tilburg',    'intake'),
  ('Joris',    'Smit',           'Piusstraat 19, 5021 JB Tilburg',      'intake'),
  ('Karin',    'Visser',         'Hoefstraat 7, 5014 NJ Tilburg',       'volunteer'),
  ('Lars',     'Mulder',         'Lovense Kanaaldijk 3, 5015 BB Tilburg','volunteer'),
  ('Mila',     'de Boer',        'Besterdring 130, 5014 HL Tilburg',    'volunteer'),
  ('Noah',     'Peters',         'Enschotsestraat 61, 5014 DC Tilburg', 'volunteer'),
  ('Olga',     'Kowalska',       'Hasseltstraat 222, 5046 LP Tilburg',  'volunteer'),
  ('Pieter',   'Hendriks',       'Ringbaan-Oost 15, 5013 CA Tilburg',   'volunteer'),
  ('Quinten',  'van Dijk',       'Oisterwijksebaan 40, 5014 KA Tilburg','volunteer'),
  ('Riet',     'Willems',        'Prinsenhoeven 9, 5017 GA Tilburg',    'volunteer'),
  ('Sanne',    'van Leeuwen',    'Heuvelring 77, 5038 CL Tilburg',      'volunteer'),
  ('Tom',      'Dekker',         'Gasthuisring 52, 5041 DT Tilburg',    'volunteer'),
  ('Umut',     'Yilmaz',         'Ringbaan-Zuid 180, 5022 PK Tilburg',  'volunteer'),
  ('Vera',     'Meijer',         'Schoolstraat 23, 5038 BV Tilburg',    'volunteer'),
  ('Wim',      'van der Linden', 'Tivolistraat 14, 5017 HP Tilburg',    'volunteer'),
  ('Yara',     'Bos',            'Koestraat 66, 5014 EK Tilburg',       'volunteer'),
  ('Zeynep',   'Kaya',           'Wandelboslaan 101, 5042 PD Tilburg',  'volunteer'),
  ('Gerrit',   'Vos',            'Reitseplein 4, 5037 AA Tilburg',      'volunteer'),
  ('Ellen',    'Kuipers',        'Kapelhof 18, 5046 BW Tilburg',        'volunteer'),
  ('Daan',     'Schouten',       'Spoorlaan 350, 5038 CC Tilburg',      'volunteer'),
  ('Lotte',    'Verhoeven',      'Bisschop Zwijsenstraat 8, 5021 KA Tilburg', 'volunteer')
) as u(firstName, lastName, address, roleName);


-- ============================================================
-- 3. Allergieën en voedseltypes
-- ============================================================

-- Tabel allergies: de 14 allergenen die volgens EU-regels op etiketten moeten staan.
insert into allergies (name, label) values
  ('gluten',      'Gluten'),
  ('crustaceans', 'Schaaldieren'),
  ('eggs',        'Eieren'),
  ('fish',        'Vis'),
  ('peanuts',     'Pinda''s'),
  ('soy',         'Soja'),
  ('milk',        'Melk (lactose)'),
  ('nuts',        'Noten'),
  ('celery',      'Selderij'),
  ('mustard',     'Mosterd'),
  ('sesame',      'Sesamzaad'),
  ('sulphites',   'Sulfiet'),
  ('lupin',       'Lupine'),
  ('molluscs',    'Weekdieren');

-- Tabel food_types: soorten voedsel met hun eenheid (weight_type enum).
-- 'gram' = gewogen product, 'liter' = vloeistof, 'stuks' = per stuk geteld.
insert into food_types (name, label, weight_type) values
  ('rice',            'Rijst',                    'gram'),
  ('pasta',           'Pasta',                    'gram'),
  ('bread',           'Brood',                    'stuks'),
  ('cereal',          'Ontbijtgranen',            'gram'),
  ('oatmeal',         'Havermout',                'gram'),
  ('flour',           'Bloem',                    'gram'),
  ('milk',            'Melk',                     'liter'),
  ('yoghurt',         'Yoghurt',                  'liter'),
  ('cheese',          'Kaas',                     'gram'),
  ('butter',          'Boter',                    'gram'),
  ('eggs',            'Eieren',                   'stuks'),
  ('cannedTomatoes',  'Tomaten in blik',          'stuks'),
  ('cannedBeans',     'Bonen in blik',            'stuks'),
  ('cannedTuna',      'Tonijn in blik',           'stuks'),
  ('cannedSoup',      'Soep in blik',             'stuks'),
  ('cannedVegetables','Groente in blik',          'stuks'),
  ('peanutButter',    'Pindakaas',                'stuks'),
  ('chocolateSpread', 'Chocoladepasta',           'stuks'),
  ('jam',             'Jam',                      'stuks'),
  ('cookies',         'Koekjes',                  'stuks'),
  ('crackers',        'Crackers',                 'stuks'),
  ('nutMix',          'Notenmix',                 'gram'),
  ('cookingOil',      'Bak- en braadolie',        'liter'),
  ('pastaSauce',      'Pastasaus',                'stuks'),
  ('soySauce',        'Sojasaus',                 'stuks'),
  ('mustard',         'Mosterd',                  'stuks'),
  ('potatoes',        'Aardappelen',              'kg'),
  ('apples',          'Appels',                   'kg'),
  ('bananas',         'Bananen',                  'kg'),
  ('carrots',         'Wortels',                  'kg'),
  ('onions',          'Uien',                     'kg'),
  ('frozenFish',      'Diepvriesvis',             'gram'),
  ('frozenVegetables','Diepvriesgroente',         'gram'),
  ('babyFormula',     'Babyvoeding (poeder)',     'gram'),
  ('babyJars',        'Babyvoeding (potjes)',     'stuks'),
  ('juice',           'Vruchtensap',              'liter'),
  ('coffee',          'Koffie',                   'gram'),
  ('tea',             'Thee',                     'stuks'),
  ('sugar',           'Suiker',                   'gram'),
  ('vinegar',         'Azijn',                    'liter');

-- Koppeltabel food_type_allergies: welke allergenen een voedseltype bevat.
-- Paren van (voedseltype, allergie) worden via hun naam opgezocht.
insert into food_type_allergies (food_type_id, allergy_id)
select ft.id, a.id
from (values
  ('pasta','gluten'), ('pasta','eggs'),
  ('bread','gluten'), ('bread','sesame'), ('bread','soy'),
  ('cereal','gluten'), ('cereal','nuts'),
  ('oatmeal','gluten'),
  ('flour','gluten'),
  ('milk','milk'), ('yoghurt','milk'), ('cheese','milk'), ('butter','milk'),
  ('eggs','eggs'),
  ('cannedTuna','fish'),
  ('cannedSoup','celery'), ('cannedSoup','gluten'),
  ('peanutButter','peanuts'),
  ('chocolateSpread','milk'), ('chocolateSpread','nuts'), ('chocolateSpread','soy'),
  ('cookies','gluten'), ('cookies','eggs'), ('cookies','milk'),
  ('crackers','gluten'), ('crackers','sesame'),
  ('nutMix','nuts'), ('nutMix','peanuts'),
  ('pastaSauce','celery'),
  ('soySauce','soy'), ('soySauce','gluten'),
  ('mustard','mustard'),
  ('frozenFish','fish'), ('frozenFish','gluten'),
  ('babyFormula','milk'), ('babyFormula','soy'),
  ('vinegar','sulphites')
) as pairs(foodTypeName, allergyName)
join food_types ft on ft.name = pairs.foodTypeName
join allergies a on a.name = pairs.allergyName;


-- ============================================================
-- 4. Donaties en voorraad
-- ============================================================

-- Tabel donations: 80 donaties verspreid over de afgelopen 90 dagen.
-- donorIndex (integer) kiest steeds een donateur uit de lijst hieronder.
-- extras (json): vrije extra informatie, zoals type donateur en een opmerking.
insert into donations (name, mail_address, address, donated_at, extras)
select
  donor.donorName,
  donor.donorMail,
  donor.donorAddress,
  now() - (random() * interval '90 days'),
  json_build_object(
    'donorType', donor.donorType,
    'deliveredBy', case when random() < 0.5 then 'ophalen' else 'brengen' end,
    'note', case when random() < 0.2 then 'Deels beschadigde verpakkingen' end
  )
from generate_series(1, 80) as donationNumber
cross join lateral (
  -- Kies per donatie een willekeurige donateur.
  -- "donationNumber > 0" maakt de subquery afhankelijk van de rij, zodat hij per rij opnieuw kiest.
  select *
  from (values
    ('Albert Heijn Westpoint', 'westpoint@ah-test.nl', 'Ringbaan-West 300, Tilburg', 'supermarkt'),
    ('Jumbo Heyhoef', 'heyhoef@jumbo-test.nl', 'Heyhoefplein 2, Tilburg', 'supermarkt'),
    ('Lidl Ringbaan-Oost', 'tilburg@lidl-test.nl', 'Ringbaan-Oost 400, Tilburg', 'supermarkt'),
    ('Bakkerij Van Rooij', 'info@bakkerij-test.nl', 'Noordhoekring 12, Tilburg', 'bakker'),
    ('Groenteboer De Kar', 'dekar@groente-test.nl', 'Westermarkt 5, Tilburg', 'groenteboer'),
    ('Kerkgemeenschap Noord', 'diaconie@kerk-test.nl', 'Kruisvaardersstraat 1, Tilburg','kerk'),
    ('Basisschool De Linde', 'info@delinde-test.nl', 'Lindeboomstraat 30, Tilburg', 'school'),
    ('Fontys Inzamelactie', 'inzamel@fontys-test.nl', 'Professor Goossenslaan 1, Tilburg', 'school'),
    ('Particulier', null, null, 'particulier'),
    ('Particulier', null, null, 'particulier')
  ) as donorList(donorName, donorMail, donorAddress, donorType)
  where donationNumber > 0
  order by random()
  limit 1
) as donor;

-- Tabel food: per donatie 2 tot 8 voorraaditems.
-- amount (bigint): hoeveelheid in de eenheid van het voedseltype
--   (gram en kg als heel getal, liter als heel getal, stuks als aantal).
-- next_date (date): houdbaarheidsdatum; vers spul (groente, fruit, zuivel, brood) verloopt sneller.
insert into food (food_type_id, donation_id, amount, next_date)
select
  pickedType.id,
  d.id,
  case pickedType.weight_type
    when 'gram'  then (250 + floor(random() * 20) * 250)::bigint   -- 250 g tot 5 kg
    when 'kg'    then (1 + floor(random() * 15))::bigint           -- 1 tot 15 kg
    when 'liter' then (1 + floor(random() * 12))::bigint           -- 1 tot 12 liter
    else              (1 + floor(random() * 24))::bigint           -- 1 tot 24 stuks
  end,
  (d.donated_at + case
    -- Brood, bananen en verse zuivel: 2 tot 7 dagen houdbaar
    when pickedType.name in ('bread', 'bananas', 'milk', 'yoghurt')
      then interval '1 day' * (2 + floor(random() * 6))
    -- Fruit, groente, kaas, boter, eieren en sap: 10 tot 34 dagen
    when pickedType.name in ('apples', 'carrots', 'cheese', 'butter', 'eggs', 'juice')
      then interval '1 day' * (10 + floor(random() * 25))
    -- Aardappelen en uien: 20 tot 59 dagen
    when pickedType.name in ('potatoes', 'onions')
      then interval '1 day' * (20 + floor(random() * 40))
    -- Houdbare producten: 60 dagen tot ruim een jaar
    else interval '1 day' * (60 + floor(random() * 500))
  end)::date
from donations d
cross join lateral (
  -- Kies per donatie een willekeurig aantal (2 t/m 8) verschillende voedseltypes.
  select ft.id, ft.name, ft.weight_type
  from food_types ft
  where d.id > 0
  order by random()
  limit 2 + floor(random() * 7)::int
) as pickedType;


-- ============================================================
-- 5. Gezinnen
-- ============================================================

-- Tabel families: 50 gezinnen.
-- members (json): aantal gezinsleden per leeftijdsgroep,
--   bijvoorbeeld {"0_to_5": 1, "6_to_12": 2, "13_to_18": 0, "19_plus": 2}.
-- Ongeveer 1 op de 5 gezinnen heeft geen e-mailadres (mail_address = null).
insert into families (name, address, mail_address, members)
select
  'Familie ' || lastNames[1 + (familyNumber - 1) % array_length(lastNames, 1)],
  streets[1 + floor(random() * array_length(streets, 1))::int]
    || ' ' || (1 + floor(random() * 250))::int
    || ', ' || (5010 + floor(random() * 40))::int || ' '
    || chr(65 + floor(random() * 26)::int) || chr(65 + floor(random() * 26)::int)
    || ' Tilburg',
  case when random() < 0.8
    then 'gezin' || familyNumber || '@mail-test.nl'
  end,
  json_build_object(
    '0_to_5',   floor(random() * 3)::int,
    '6_to_12',  floor(random() * 3)::int,
    '13_to_18', floor(random() * 3)::int,
    '19_plus',  1 + floor(random() * 2)::int     -- altijd minstens één volwassene
  )
from generate_series(1, 50) as familyNumber,
lateral (select
  -- lastNames (text[]): achternamen om de gezinsnamen mee te maken
  array[
    'Aksoy', 'Bouali', 'Claassen', 'Diallo', 'Evers', 'Fransen', 'Gerritsen',
    'Hamidi', 'Ivanova', 'Janssens', 'Koster', 'Lambrechts', 'Martens',
    'Nowak', 'Oosterhout', 'Prins', 'Quist', 'Rachidi', 'Sanders',
    'Timmermans', 'Uitdehaag', 'Verbeek', 'Wouters', 'Xhaka', 'Yildiz',
    'Zwart', 'Achterberg', 'Brouwer', 'Coenen', 'Dogan', 'Engelen', 'Faber',
    'Goossens', 'Haddou', 'IJzerman', 'Jacobs', 'Kok', 'Lammers', 'Mertens',
    'Nijhof', 'Ozturk', 'Pauwels', 'Rutten', 'Snijders', 'Theunissen',
    'Van Gils', 'Wagemakers', 'Yusuf', 'Zegers', 'Adamczyk'
  ] as lastNames,
  -- streets (text[]): straatnamen voor de adressen
  array[
    'Lijnsheike', 'Kruisvaardersstraat', 'Groenstraat', 'Insulindestraat',
    'Bart Verhallenpad', 'Pater van den Elsenlaan', 'Hoogvensestraat',
    'Jan Heijnsstraat', 'Wassenaerstraat', 'Lourdesplein', 'Brabantlaan',
    'Opaalstraat', 'Smaragdstraat', 'Kommerstraat', 'Ruysdaelstraat',
    'Vincent van Goghlaan'
  ] as streets
) as nameLists;

-- Koppeltabel family_allergies: ongeveer 40% van de gezinnen heeft 1 of 2 allergieën.
insert into family_allergies (family_id, allergy_id)
select f.id, pickedAllergy.id
from families f
cross join lateral (
  select a.id
  from allergies a
  -- Melk, gluten, pinda's, noten en eieren komen het vaakst voor, dus die kiezen we vaker.
  where a.name in ('milk','gluten','peanuts','nuts','eggs','soy','fish','sesame','celery')
    and f.id > 0
  order by random()
  limit case when random() < 0.4 then 1 + floor(random() * 2)::int else 0 end
) as pickedAllergy;


-- ============================================================
-- 6. Pakketten
-- ============================================================

-- Tabel packages: elk gezin krijgt 1 tot 6 pakketten in de afgelopen 60 dagen.
-- created_by (integer): een willekeurige vrijwilliger of coördinator die het pakket inpakte.
insert into packages (family_id, created_at, created_by)
select
  f.id,
  now() - (random() * interval '60 days'),
  (select u.id
   from users u
   join roles r on r.id = u.role_id
   where r.name in ('volunteer','coordinator') and f.id > 0 and packageNumber > 0
   order by random()
   limit 1)
from families f
cross join lateral generate_series(1, 1 + floor(random() * 6)::int) as packageNumber;

-- Koppeltabel package_items: per pakket 5 tot 10 verschillende producten uit de voorraad.
-- amount (bigint): een klein deel van de voorraad, nooit meer dan er in dat voorraaditem zat.
-- Producten waar het gezin allergisch voor is, worden overgeslagen
-- (net zoals het echte systeem dat moet doen).
insert into package_items (package_id, food_id, amount)
select
  p.id,
  pickedFood.id,
  greatest(1, least(pickedFood.amount,
    case pickedFood.weight_type
      when 'gram'  then 250 * (1 + floor(random() * 4))   -- 250 tot 1000 g
      when 'kg'    then 1 + floor(random() * 3)           -- 1 tot 3 kg
      when 'liter' then 1 + floor(random() * 2)           -- 1 tot 2 liter
      else              1 + floor(random() * 3)           -- 1 tot 3 stuks
    end))::bigint
from packages p
cross join lateral (
  select fo.id, fo.amount, ft.weight_type
  from food fo
  join food_types ft on ft.id = fo.food_type_id
  where not exists (
    -- Allergiecontrole: sla voedseltypes over die een allergeen van dit gezin bevatten.
    select 1
    from food_type_allergies fta
    join family_allergies fa on fa.allergy_id = fta.allergy_id
    where fta.food_type_id = fo.food_type_id
      and fa.family_id = p.family_id
  )
  order by random()
  limit 5 + floor(random() * 6)::int
) as pickedFood;


-- ============================================================
-- 7. Diensten (shifts) en aanmeldingen (shiftUsers)
-- ============================================================

-- Tabel shifts: elke werkdag van 4 weken geleden tot 4 weken vooruit twee diensten.
-- startTime / endTime (timestamptz): ochtenddienst 09:00-13:00, middagdienst 13:00-17:00.
-- isOpen (boolean): wordt hieronder pas ingesteld, op basis van het aantal aanmeldingen.
insert into shifts ("title", "startTime", "endTime", "notes")
select
  case
    when extract(isodow from shiftDay) in (2, 4) and shiftSlot = 1 then 'Donaties innemen'
    when extract(isodow from shiftDay) = 5 and shiftSlot = 2      then 'Pakketten uitdelen'
    when shiftSlot = 1                                             then 'Pakketten inpakken'
    else                                                                'Voorraad sorteren'
  end,
  shiftDay + case when shiftSlot = 1 then time '09:00' else time '13:00' end,
  shiftDay + case when shiftSlot = 1 then time '13:00' else time '17:00' end,
  case when random() < 0.15 then 'Graag dichte schoenen dragen i.v.m. magazijn' end
from generate_series(current_date - 28, current_date + 28, interval '1 day') as shiftDay,
     generate_series(1, 2) as shiftSlot
where extract(isodow from shiftDay) between 1 and 5;   -- alleen maandag t/m vrijdag

-- Koppeltabel shiftUsers: per dienst 0 tot 4 vrijwilligers.
-- Diensten in de toekomst hebben gemiddeld minder aanmeldingen, zodat er openstaande diensten zijn.
-- signedUpAt (timestamptz): 1 tot 14 dagen vóór de start van de dienst.
insert into "shiftUsers" ("shiftId", "userId", "signedUpAt")
select
  s."id",
  pickedUser.id,
  s."startTime" - (interval '1 day' * (1 + floor(random() * 14)))
from shifts s
cross join lateral (
  select u.id
  from users u
  join roles r on r.id = u.role_id
  where r.name in ('volunteer','coordinator','intake') and s."id" > 0
  order by random()
  limit case
    when s."startTime" < now() then 2 + floor(random() * 3)::int   -- verleden: 2 tot 4
    else floor(random() * 4)::int                                   -- toekomst: 0 tot 3
  end
) as pickedUser;

-- isOpen bijwerken:
-- een dienst staat open als hij nog moet beginnen én er minder dan 3 vrijwilligers op staan.
update shifts s
set "isOpen" = s."startTime" > now()
  and (select count(*) from "shiftUsers" su where su."shiftId" = s."id") < 3;


commit;


-- ============================================================
-- Controle: hoeveel rijen staan er nu in elke tabel?
-- ============================================================
select 'roles' as tableName, count(*) from roles
union all select 'permissions', count(*) from permissions
union all select 'role_permissions', count(*) from role_permissions
union all select 'users', count(*) from users
union all select 'allergies', count(*) from allergies
union all select 'food_types', count(*) from food_types
union all select 'food_type_allergies', count(*) from food_type_allergies
union all select 'donations', count(*) from donations
union all select 'food', count(*) from food
union all select 'families', count(*) from families
union all select 'family_allergies', count(*) from family_allergies
union all select 'packages', count(*) from packages
union all select 'package_items', count(*) from package_items
union all select 'shifts', count(*) from shifts
union all select 'shiftUsers', count(*) from "shiftUsers";
