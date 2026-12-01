-- VentaFácil VZ · migración 003: pedidos de WhatsApp
-- Ejecutar en el SQL Editor de un proyecto que YA tiene la tabla shop_data
-- y las funciones RPC (migración 002 aplicada). Es idempotente: se puede
-- ejecutar más de una vez sin daño.
--
-- QUÉ CAMBIA: la sección 'orders' pasa a ser válida en sync_push y se crea
-- la función sync_add_order, que agrega un pedido pendiente de forma
-- atómica en el servidor (sin duplicarlo si llega dos veces). El bot de
-- WhatsApp la usa para registrar pedidos; la app los muestra en la
-- pestaña Pedidos, donde se aceptan (venta + descuento de stock) o se
-- rechazan.
--
-- CUÁNDO EJECUTARLA: DESPUÉS de mergear el PR que trae la pestaña Pedidos
-- y de que el despliegue esté en vivo. Hasta que se ejecute, los pedidos de
-- WhatsApp no pueden guardarse: el bot le dice al cliente que hubo un
-- problema y el pedido queda abierto para reintentarlo. La app no se
-- rompe sin la migración: no empuja una lista de pedidos vacía antes de
-- que exista la fila remota.
--
-- NO borra la tabla ni los datos: solo amplía la lista de secciones y
-- agrega una función. Crea la fila 'orders' vacía para las tiendas que ya
-- existen.

-- Ampliar la lista de secciones válidas (la restricción se recrea).
alter table public.shop_data drop constraint if exists shop_data_section_check;
alter table public.shop_data add constraint shop_data_section_check
  check (section in ('products', 'sales', 'customers', 'settings', 'cart', 'orders'));

-- sync_push con 'orders' en la lista blanca (misma función que en la
-- migración 002, más la sección nueva).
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
-- cliente): si un pedido con el mismo id ya existe, no se duplica.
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
revoke all on function public.sync_push(text, text, jsonb, timestamptz) from public;
grant execute on function public.sync_push(text, text, jsonb, timestamptz) to anon;
revoke all on function public.sync_add_order(text, jsonb) from public;
grant execute on function public.sync_add_order(text, jsonb) to anon;

-- Fila 'orders' vacía para las tiendas que ya existen, para que la app la
-- encuentre al sincronizar sin tener que crearla.
insert into public.shop_data (shop_code, section, data, updated_at)
select distinct shop_code, 'orders', '[]'::jsonb, now()
from public.shop_data
on conflict (shop_code, section) do nothing;
