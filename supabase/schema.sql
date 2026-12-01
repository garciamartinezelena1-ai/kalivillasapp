-- KALI · esquema de la base de datos (Supabase / Postgres)
-- Pega este archivo entero en Supabase > SQL Editor > New query > Run.

-- 1. Una sola tabla de documentos: cada fila es un dato de la app (reserva, fichaje, adelanto...)
create table if not exists public.docs (
  collection text not null,
  id         text not null,
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (collection, id)
);

-- 2. Quién es quién: une cada cuenta de acceso con una persona de la app
create table if not exists public.profiles (
  user_id   uuid primary key references auth.users (id) on delete cascade,
  person_id text not null unique,
  role      text not null check (role in ('admin', 'worker'))
);

alter table public.docs     enable row level security;
alter table public.profiles enable row level security;

-- 3. Funciones de ayuda
create or replace function public.me_person() returns text
language sql stable security definer set search_path = public as
$$ select person_id from public.profiles where user_id = auth.uid() $$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select role = 'admin' from public.profiles where user_id = auth.uid()), false) $$;

-- Lista de nombres para la pantalla de entrada (solo nombre, puesto y emoji; nada de dinero)
create or replace function public.login_people()
returns table (id text, name text, role text, job text, emoji text)
language sql stable security definer set search_path = public as
$$ select d.id, d.data->>'name', d.data->>'role', d.data->>'job', d.data->>'emoji'
   from public.docs d where d.collection = 'people' order by d.data->>'name' $$;

-- Cambia solo algunos campos de un dato (respeta las reglas de privacidad de abajo)
create or replace function public.merge_doc(p_collection text, p_id text, p_patch jsonb)
returns void language plpgsql security invoker set search_path = public as
$$ begin
  update public.docs set data = data || p_patch, updated_at = now()
   where collection = p_collection and id = p_id;
  if not found then raise exception 'no se puede modificar este dato'; end if;
end $$;

grant execute on function public.login_people() to anon, authenticated;
grant execute on function public.merge_doc(text, text, jsonb) to authenticated;
grant execute on function public.me_person() to authenticated;
grant execute on function public.is_admin() to authenticated;

-- 4. Reglas de privacidad
--    Todos ven: personas (nombre), reservas, limpiezas.
--    Cada trabajador solo ve lo SUYO: fichajes, adelantos, pagos, trabajos pagados y su salario.
--    Los trabajos y las notas del día solo los ve quien las tenga asignadas, o si son «para todos».
--    Daniel y Elena (admin) ven y cambian todo.
drop policy if exists docs_select on public.docs;
create policy docs_select on public.docs for select to authenticated using (
  public.is_admin()
  or collection in ('people', 'bookings', 'cleanings', 'meta')
  or (collection in ('punches', 'advances', 'payments', 'works') and data->>'personId' = public.me_person())
  or (collection = 'pay' and id = public.me_person())
  or (collection in ('tasks', 'notes') and coalesce(data->>'assignedTo', '') in ('', public.me_person()))
);

drop policy if exists docs_insert on public.docs;
create policy docs_insert on public.docs for insert to authenticated with check (
  public.is_admin()
  or (collection = 'punches' and data->>'personId' = public.me_person())
);

drop policy if exists docs_update on public.docs;
create policy docs_update on public.docs for update to authenticated using (
  public.is_admin()
  or (collection = 'punches' and data->>'personId' = public.me_person())
  or collection = 'cleanings'
  or (collection = 'tasks' and coalesce(data->>'assignedTo', '') in ('', public.me_person()))
  or (collection = 'people' and id = public.me_person())
) with check (
  public.is_admin()
  or (collection = 'punches' and data->>'personId' = public.me_person())
  or collection = 'cleanings'
  or (collection = 'tasks' and coalesce(data->>'assignedTo', '') in ('', public.me_person()))
  or (collection = 'people' and id = public.me_person())
);

drop policy if exists docs_delete on public.docs;
create policy docs_delete on public.docs for delete to authenticated using (public.is_admin());

drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- 5. Cambios en directo: cuando alguien guarda algo, a los demás les aparece solo
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin
      alter publication supabase_realtime add table public.docs;
    exception when duplicate_object then null;
    end;
  end if;
end $$;
