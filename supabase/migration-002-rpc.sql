-- VentaFácil VZ · migración 002: endurecer la sincronización con funciones RPC
-- Ejecutar en el SQL Editor de un proyecto que YA tiene la tabla shop_data
-- (creada con el schema.sql anterior). Es idempotente: se puede ejecutar
-- más de una vez sin daño.
--
-- QUÉ CAMBIA: la clave anónima pierde el acceso directo a la tabla
-- (la política permisiva anterior se elimina) y solo puede llamar a
-- sync_pull / sync_push, que validan el código de tienda en el servidor y
-- solo tocan las filas de esa tienda.
--
-- CUÁNDO EJECUTARLA: DESPUÉS de mergear el PR que trae este cambio y de que
-- el despliegue esté en vivo. Si se ejecuta antes, la versión actual de la
-- app deja de sincronizar (muestra un error; los datos locales no se tocan)
-- hasta que cargue el código nuevo.
--
-- NO borra la tabla ni los datos: solo cambia permisos, política y funciones.

create table if not exists public.shop_data (
  shop_code text not null,
  section text not null check (section in ('products', 'sales', 'customers', 'settings', 'cart')),
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (shop_code, section)
);

alter table public.shop_data enable row level security;

-- Sin acceso directo a la tabla para la clave anónima: ni leer, ni escribir,
-- ni borrar. Todo pasa por sync_pull / sync_push.
revoke all on public.shop_data from anon;
drop policy if exists "Acceso por codigo de tienda" on public.shop_data;

-- Devuelve las secciones de una tienda. Valida el formato del código en el
-- servidor; un código con otro formato da error y no devuelve nada.
create or replace function public.sync_pull(p_shop_code text)
returns table(section text, data jsonb, updated_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_shop_code !~ '^[A-Z0-9]{4}-[A-Z0-9]{4}$' then
    raise exception 'codigo de tienda invalido';
  end if;
  return query
    select s.section, s.data, s.updated_at
    from public.shop_data s
    where s.shop_code = p_shop_code;
end;
$$;

-- Guarda una sección de una tienda. Valida el código y la sección en el
-- servidor antes de escribir; la app sigue decidiendo qué es más reciente.
create or replace function public.sync_push(
  p_shop_code text,
  p_section text,
  p_data jsonb,
  p_updated_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_shop_code !~ '^[A-Z0-9]{4}-[A-Z0-9]{4}$' then
    raise exception 'codigo de tienda invalido';
  end if;
  if p_section not in ('products', 'sales', 'customers', 'settings', 'cart') then
    raise exception 'seccion invalida';
  end if;
  insert into public.shop_data (shop_code, section, data, updated_at)
  values (p_shop_code, p_section, p_data, p_updated_at)
  on conflict (shop_code, section) do update
    set data = excluded.data,
        updated_at = excluded.updated_at;
end;
$$;

-- Solo la clave anónima puede llamar a las funciones; nadie más (ni siquiera
-- otros roles) las ejecuta por defecto.
revoke all on function public.sync_pull(text) from public;
grant execute on function public.sync_pull(text) to anon;
revoke all on function public.sync_push(text, text, jsonb, timestamptz) from public;
grant execute on function public.sync_push(text, text, jsonb, timestamptz) to anon;
