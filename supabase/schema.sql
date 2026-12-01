-- VentaFácil VZ · sincronización multi-dispositivo (Supabase)
-- Ejecutar en el SQL Editor del proyecto (una sola vez).
-- La app usa solo la API REST (PostgREST) con la clave anónima; no hay
-- cuentas de usuario. La clave anónima NO toca la tabla directamente: solo
-- puede llamar a las funciones sync_pull, sync_push y sync_add_order, que
-- validan el código de tienda en el servidor y solo tocan las filas de esa
-- tienda.
-- El código de tienda es un SECRETO COMPARTIDO, no una contraseña: quien lo
-- conozca puede leer y escribir los datos de esa tienda.
-- No compartas el código fuera de tu negocio.

create table if not exists public.shop_data (
  shop_code text not null,
  section text not null check (section in ('products', 'sales', 'customers', 'settings', 'cart', 'orders')),
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (shop_code, section)
);

alter table public.shop_data enable row level security;

-- Sin acceso directo a la tabla para la clave anónima: ni leer, ni escribir,
-- ni borrar. Todo pasa por sync_pull / sync_push / sync_add_order.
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
  if p_section not in ('products', 'sales', 'customers', 'settings', 'cart', 'orders') then
    raise exception 'seccion invalida';
  end if;
  insert into public.shop_data (shop_code, section, data, updated_at)
  values (p_shop_code, p_section, p_data, p_updated_at)
  on conflict (shop_code, section) do update
    set data = excluded.data,
        updated_at = excluded.updated_at;
end;
$$;

-- Agrega un pedido pendiente a la sección 'orders' de una tienda, en el
-- servidor y de una sola vez (sin leer-modificar-escribir desde el
-- cliente): si un pedido con el mismo id ya existe, no se duplica. La usa
-- el bot de WhatsApp; la app muestra los pedidos en la pestaña Pedidos.
create or replace function public.sync_add_order(
  p_shop_code text,
  p_order jsonb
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
  if p_order is null or jsonb_typeof(p_order) <> 'object'
     or not (p_order ? 'id')
     or not (p_order ? 'items')
     or jsonb_typeof(p_order -> 'items') <> 'array'
     or jsonb_array_length(p_order -> 'items') = 0
     or not (p_order ->> 'status' = 'pending') then
    raise exception 'pedido invalido';
  end if;
  insert into public.shop_data (shop_code, section, data, updated_at)
  values (p_shop_code, 'orders', jsonb_build_array(p_order), now())
  on conflict (shop_code, section) do update
    set data = case
      when jsonb_typeof(public.shop_data.data) <> 'array' then jsonb_build_array(p_order)
      when exists (
        select 1 from jsonb_array_elements(public.shop_data.data) as elem
        where elem ->> 'id' = p_order ->> 'id'
      ) then public.shop_data.data
      else (
        select jsonb_agg(elem) from (
          select elem from jsonb_array_elements(public.shop_data.data) as elem
          union all select p_order as elem
        ) s
      )
    end,
    updated_at = now();
end;
$$;

-- Solo la clave anónima puede llamar a las funciones; nadie más (ni siquiera
-- otros roles) las ejecuta por defecto.
revoke all on function public.sync_pull(text) from public;
grant execute on function public.sync_pull(text) to anon;
revoke all on function public.sync_push(text, text, jsonb, timestamptz) from public;
grant execute on function public.sync_push(text, text, jsonb, timestamptz) to anon;
revoke all on function public.sync_add_order(text, jsonb) from public;
grant execute on function public.sync_add_order(text, jsonb) to anon;
