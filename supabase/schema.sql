-- VentaFácil VZ · sincronización multi-dispositivo (Supabase)
-- Ejecutar en el SQL Editor del proyecto (una sola vez).
-- La app usa solo la API REST (PostgREST) con la clave anónima; no hay
-- cuentas de usuario. El código de tienda es un SECRETO COMPARTIDO, no una
-- contraseña: quien lo conozca puede leer y escribir los datos de esa tienda.
-- RLS está activado, pero con acceso anónimo no hay identidad contra la que
-- filtrar por código: la app siempre consulta con shop_code=eq.<código>.
-- No compartas el código fuera de tu negocio.

create table if not exists public.shop_data (
  shop_code text not null,
  section text not null check (section in ('products', 'sales', 'customers', 'settings', 'cart')),
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (shop_code, section)
);

alter table public.shop_data enable row level security;

drop policy if exists "Acceso por codigo de tienda" on public.shop_data;
create policy "Acceso por codigo de tienda" on public.shop_data
  for all to anon using (true) with check (true);
