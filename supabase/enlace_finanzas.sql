-- KALI · enlace con Finanzas Los Pollos (un solo sentido: villas -> finanzas).
-- Cada pago o adelanto aprobado del equipo se apunta como gasto en Finanzas.
-- Solo desde el 2026-12-27: lo anterior ya estaba apuntado a mano.
create extension if not exists pg_net;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.docs_to_finanzas() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  base text := 'https://ywiizlmarvnogebnxtaj.supabase.co/rest/v1/movements';
  k text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inl3aWl6bG1hcnZub2dlYm54dGFqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODkwMDYwMTYsImV4cCI6MjEwNDU4MjAxNn0.dopPBHhq0rwPvBglgN72_50qNGvlCANQwBwxIVNCiCQ';
  h jsonb; coll text; rid text; d jsonb; mid text; who text; amt numeric; rate numeric := 67;
begin
  begin
    if tg_op = 'DELETE' then coll := old.collection; rid := old.id; d := old.data;
    else coll := new.collection; rid := new.id; d := new.data; end if;
    if coll not in ('payments','advances') or coalesce(d->>'date','') < '2026-12-27' then return null; end if;
    mid := 'kv-' || coll || '-' || rid;
    h := jsonb_build_object('apikey', k, 'Authorization', 'Bearer ' || k, 'Content-Type', 'application/json',
                            'Prefer', 'resolution=merge-duplicates,return=minimal');
    amt := coalesce(nullif(d->>'amount','')::numeric, 0);
    if tg_op = 'DELETE' or amt <= 0 or (coll = 'advances' and coalesce(d->>'status','') <> 'approved') then
      perform net.http_delete(url := base || '?id=eq.' || mid, headers := h);
      return null;
    end if;
    who := d->>'personId';
    perform net.http_post(url := base, headers := h, body := jsonb_build_object(
      'id', mid, 'date', d->>'date', 'person', 'shared', 'type', 'out',
      'category', case who when 'eric' then 'Salario Eric' when 'jovie' then 'Salario Jovie'
                           when 'mark' then 'Salario Mark' else 'Otros gastos negocio' end,
      'amount', round(amt / rate, 2),
      'note', trim(case coll when 'advances' then 'Adelanto' else 'Pago' end || ' (app villas) ' || coalesce(d->>'note','')) || ' ⟦₱' || trim_scale(amt) || '@' || rate || '⟧'));
  exception when others then
    raise warning 'enlace finanzas: %', sqlerrm; -- nunca bloquea la app de villas
  end;
  return null;
end $$;
revoke all on function private.docs_to_finanzas() from public, anon, authenticated;

drop trigger if exists docs_to_finanzas on public.docs;
create trigger docs_to_finanzas after insert or update or delete on public.docs
  for each row execute function private.docs_to_finanzas();
