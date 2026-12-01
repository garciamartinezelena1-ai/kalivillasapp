-- KALI · vincula cada cuenta de acceso con su persona.
-- Ejecútalo DESPUÉS de crear las 4 cuentas en Authentication > Users (ver README, paso 4).
-- Los correos tienen que ser exactamente estos.
insert into public.profiles (user_id, person_id, role)
select id, 'daniel', 'admin'  from auth.users where email = 'daniel@kalivillasph.com'
on conflict (user_id) do update set person_id = excluded.person_id, role = excluded.role;

insert into public.profiles (user_id, person_id, role)
select id, 'elena', 'admin'   from auth.users where email = 'elena@kalivillasph.com'
on conflict (user_id) do update set person_id = excluded.person_id, role = excluded.role;

insert into public.profiles (user_id, person_id, role)
select id, 'eric', 'worker'   from auth.users where email = 'eric@kalivillasph.com'
on conflict (user_id) do update set person_id = excluded.person_id, role = excluded.role;

insert into public.profiles (user_id, person_id, role)
select id, 'jovie', 'worker'  from auth.users where email = 'jovie@kalivillasph.com'
on conflict (user_id) do update set person_id = excluded.person_id, role = excluded.role;

-- Comprueba que salen 4 filas:
select p.person_id, p.role, u.email from public.profiles p join auth.users u on u.id = p.user_id order by 1;
