# VentaFácil VZ

Asistente de cotizaciones por WhatsApp para comercios pequeños en Venezuela.
Agrega tus productos una vez, elige cantidades y genera un mensaje listo para
enviar con precios en **USD** y el total en **bolívares** a la tasa del BCV.

- Sin backend, sin base de datos, sin login y sin claves de API.
- Interfaz en español, pensada primero para teléfono.
- Los datos viven en `localStorage`, en el navegador de cada teléfono.

## Archivos

| Archivo | Para qué sirve |
| --- | --- |
| `index.html` | Toda la app: HTML, CSS y JavaScript en un solo archivo. |
| `manifest.json` | Nombre, colores e íconos para instalarla en la pantalla de inicio. |
| `sw.js` | Service worker que guarda la app para abrirla sin conexión. |
| `icon-*.png`, `icon.svg` | Íconos de la app. |
| `README.md` | Este documento. |

## Cómo abrirla

### En el teléfono, sin instalar nada

Copia la carpeta al teléfono (o súbela a cualquier hosting estático) y abre
`index.html` en Chrome o Safari. La app funciona, guarda los datos y consulta la
tasa. Ten en cuenta que al abrirla como archivo (`file://`) el navegador no
permite instalar el service worker, así que la app no quedará disponible offline
ni aparecerá como aplicación instalable.

### Recomendado: servirla por HTTPS o localhost

Para que funcione la instalación PWA y el modo sin conexión, la app debe
servirse por **HTTPS** (o en `localhost`). Cualquier hosting estático sirve:
GitHub Pages, Netlify, Cloudflare Pages, Vercel o un servidor propio.

Prueba local:

```sh
cd whatsappweb
python3 -m http.server 8080
```

Luego abre `http://localhost:8080` en el navegador. Para probarla desde el
teléfono en la misma red, usa la IP de tu computadora (`http://192.168.x.x:8080`);
la instalación y el service worker solo se activan en `localhost` o HTTPS.

## Instalar en la pantalla de inicio

- **Android (Chrome):** menú ⋮ → **Instalar app** (o "Añadir a pantalla de inicio").
  También aparece el botón **Instalar VentaFácil** en Ajustes cuando el navegador
  lo permite.
- **iPhone (Safari):** botón Compartir → **Añadir a pantalla de inicio**.
- En escritorio, Chrome y Edge muestran un ícono de instalación en la barra de
  direcciones.

Una vez instalada, la app abre sin barra del navegador. La primera visita debe
hacerse con conexión para que el service worker guarde la interfaz; después se
abre sin internet y usa la última tasa guardada.

## De dónde viene la tasa

Al abrir la app se consulta la tasa **oficial del BCV** en:

1. `https://ve.dolarapi.com/v1/dolares/oficial` (DolarAPI Venezuela).
2. Si esa consulta falla, se intenta `https://ve.dolarapi.com/v1/dolares` y se
   toma el registro con `fuente: "oficial"`.

Ambos endpoints son públicos, no requieren clave y permiten CORS. La app muestra
siempre:

- el valor de la tasa (Bs por dólar),
- la fecha de actualización que reporta la fuente,
- la fuente usada,
- y un aviso si la tasa tiene **más de 24 horas** o si no se pudo consultar.

Si no hay conexión o la consulta falla, se conserva la última tasa guardada. Si
nunca hubo una, ve a **Ajustes → Tasa BCV** e ingresa la tasa manualmente. La
tasa manual se guarda con la fecha del momento y se identifica como
"Tasa manual" en el mensaje.

> La tasa es una referencia. Confirma siempre el valor oficial del BCV antes de
> cerrar una venta.

## Uso rápido

1. **Catálogo:** agrega nombre, precio en USD, stock y categoría. El stock vacío
   significa "sin límite".
2. **Cotizar:** escribe el nombre del cliente, busca productos y usa **+ / −**
   para ajustar cantidades. Los totales en USD y Bs se actualizan al instante.
3. **Ajustes → Datos de pago:** activa Pago Móvil, Transferencia, Zelle o USDT y
   completa banco, teléfono/correo, cuenta y titular.
4. **Enviar por WhatsApp:** abre WhatsApp con el mensaje armado para que elijas
   el chat del cliente. Si WhatsApp no está instalado, usa **Copiar mensaje**.

El mensaje incluye cada línea con cantidad y precio, subtotal y total en USD,
total en Bs, la tasa usada con su fecha y fuente, y las formas de pago activas.

## Recibo PDF (factura)

En el detalle de la cotización, junto a **Enviar por WhatsApp**, está el botón
**Recibo PDF**. Abre un formulario para elegir cliente, método de pago (Pago Móvil,
Transferencia, Zelle, USDT, Efectivo $ o Efectivo Bs), referencia, banco (solo para
Pago Móvil y Transferencia) y fecha. Al generar, descarga un PDF A4 con el
encabezado, la tasa BCV aplicada con su fecha y fuente, la tabla de productos
(cantidad, precio unitario en USD, total en USD y total en Bs), los totales y los
datos de pago.

- Nombre del archivo: `Recibo-VentaFacil-DDMMYY.pdf`.
- La casilla **Descontar del stock** (activada por defecto) resta del catálogo las cantidades de la cotización al generar el recibo. Los productos sin límite de stock no se tocan. Si una cantidad supera el stock restante, el producto queda en 0 y se marca como agotado. Si el carrito se conserva, sus cantidades se ajustan al nuevo stock. Una cotización enviada por WhatsApp no descuenta nada: cotizar no es vender.
- El método de pago elegido se recuerda para la próxima vez.
- La opción **Limpiar carrito después de generar** vacía la cotización al terminar.
- Al terminar se abre el diálogo **Recibo generado** con estas acciones:
  - **Compartir con…** (solo si el navegador permite adjuntar archivos, p. ej.
    Chrome en Android): abre la hoja de compartir del sistema con el PDF adjunto;
    al elegir WhatsApp el archivo se envía listo.
  - **Descargar PDF**: vuelve a descargar el recibo (por si se perdió).
  - **Copiar mensaje**: copia un texto corto para pegar en el chat junto al PDF.
  - **Abrir WhatsApp**: abre `wa.me` con el resumen escrito. WhatsApp no permite
    adjuntar archivos por enlace, así que el PDF se adjunta a mano.
- En iOS Safari no existe compartir archivos: la app muestra el aviso
  “En iOS: descarga el PDF, luego adjúntalo en WhatsApp manualmente”.
- El PDF se arma con jsPDF (CDN). Sin conexión, la app avisa
  “jsPDF no disponible sin conexión” y no genera el archivo.

## Clientes guardados

Los clientes frecuentes se guardan con su nombre y su número de WhatsApp (opcional), en la pestaña **Ajustes → Clientes guardados** o desde la cotización con **Guardar este cliente**. En la cotización, **Elegir de guardados** llena el nombre del cliente; si tiene número, el botón **Enviar por WhatsApp** abre directo su chat (también al compartir un recibo), en vez del selector de contactos. Los clientes se guardan solo en este teléfono (localStorage).

## Historial de ventas

Cada recibo generado queda guardado como una venta en la pestaña **Ventas**: fecha y hora, cliente, método de pago, productos y totales en USD y Bs, con la tasa aplicada. Arriba se ven los totales de hoy y de los últimos 7 días. Toca una venta para ver sus productos; cada venta se puede eliminar. Las ventas se guardan solo en este teléfono (localStorage) y se conservan las últimas 500. Generar un recibo es lo que registra la venta; enviar una cotización por WhatsApp no.

## Catálogo CSV

Columnas: `nombre,precio_usd,stock,categoria`.

- Se aceptan comas o punto y coma como separador.
- La coma decimal también se acepta (`1,20`).
- La primera fila puede ser encabezado o no.
- Al importar, los productos se combinan por nombre: si existe se actualiza, si
  no se agrega.
- La exportación incluye BOM para que Excel abra bien los acentos.

Ejemplo:

```csv
nombre,precio_usd,stock,categoria
Harina PAN 1 kg,1.20,24,Alimentos
Café Fama de América 500 g,3.80,9,Alimentos
```

## Datos y respaldo

- Todo se guarda en `localStorage`: productos, ventas, clientes, pedidos,
  última tasa, cliente y datos de pago. No viaja a ningún servidor.
- **Restablecer demo** reemplaza el catálogo con 8 productos de ejemplo y vacía
  la cotización; no borra la tasa ni los datos de pago.
- Exporta el catálogo a CSV antes de cambiar de teléfono o borrar datos del
  navegador. El CSV solo incluye productos; los datos de pago no se exportan.

## Respaldo y restauración

En **Ajustes → Datos y respaldo** está el respaldo completo:

- **Exportar respaldo** descarga un archivo JSON
  (`VentaFacil-Respaldo-AAAAMMDD.json`) con todo: productos, ventas, clientes,
  pedidos, ajustes (datos de pago y tasa BCV) y la cotización en curso. Guárdalo fuera
  del teléfono (correo, Drive, computadora).
- **Importar respaldo** lee ese archivo y reemplaza los datos actuales después
  de pedir confirmación. Si el archivo no es un respaldo válido de VentaFácil,
  la app lo rechaza sin tocar tus datos.
- El respaldo es solo un archivo en tu poder: no hay nube ni cuentas. Para
  pasar la tienda a otro teléfono, exporta en uno e importa en el otro.

## Sincronización multi-dispositivo (Supabase)

En **Ajustes → Sincronización** puedes usar la misma tienda en otro teléfono.
Es opcional: sin configurar, la app funciona exactamente igual que antes, con
los datos solo en este teléfono. Cuando está configurada, cada sección
(productos, ventas, clientes, pedidos, ajustes, carrito) se sube y baja por separado y
gana el cambio más reciente; también sincroniza sola al abrir la app cuando hay
conexión. Sin conexión, todo sigue funcionando con los datos locales.

Para activarla:

1. Crea un proyecto gratis en [supabase.com](https://supabase.com) (plan Free).
2. En el proyecto, abre el **SQL Editor** y ejecuta el archivo
   `supabase/schema.sql` de este repo (crea la tabla `shop_data` y las
   funciones `sync_pull` / `sync_push` / `sync_add_order`).
3. En la app, ve a **Ajustes → Sincronización**: la **Project URL** y la
   **anon key** ya vienen predefinidas para este proyecto. Guarda: la app
   genera el **código de tienda**.
4. En el segundo teléfono, abre la misma sección y escribe el mismo código
   de tienda con **Unirse a esa tienda**. No hace falta pegar URL ni clave:
   ya vienen predefinidas.

La URL y la clave anónima (publicable) están predefinidas en el código como
valores por defecto; si guardas otros valores en Ajustes, esos mandan. La
clave es pública por diseño y, con las funciones RPC, no sirve para leer ni
escribir nada sin un código de tienda válido; el código sigue siendo el
secreto. Para apuntar la app a otro proyecto, pega su URL y clave en
Ajustes → Sincronización.

Si el proyecto ya existe con la versión anterior (tabla `shop_data` creada
con el schema antiguo), ejecuta en el **SQL Editor** el archivo
`supabase/migration-002-rpc.sql` DESPUÉS de mergear esta versión y de que el
despliegue esté en vivo: la migración quita el acceso directo a la tabla y
activa las funciones. Si se ejecuta antes, la app vieja deja de sincronizar
(muestra un error; los datos locales no se tocan) hasta cargar el código
nuevo.

Si el proyecto ya tiene la migración 002 y quieres los pedidos de WhatsApp,
ejecuta en el **SQL Editor** el archivo `supabase/migration-003-orders.sql`
DESPUÉS de mergear la versión con la pestaña Pedidos y de que el despliegue
esté en vivo: la migración admite la sección `orders` y crea la función
`sync_add_order` que usa el bot. Hasta que se ejecute, los pedidos de
WhatsApp no pueden guardarse (el bot le dice al cliente que hubo un
problema); la app no se rompe sin la migración.

> La clave anónima no toca la tabla directamente: solo puede llamar a
> `sync_pull`, `sync_push` y `sync_add_order`, que validan el código de tienda en el servidor
> y solo tocan las filas de esa tienda. El código de tienda sigue siendo un
> secreto compartido, no una contraseña: quien lo conozca puede leer y
> cambiar los datos de la tienda. No lo compartas fuera de tu negocio. La
> clave guardada es la anónima (pública); nunca guardes la `service_role`
> en la app.

## Pedidos de WhatsApp

La pestaña **Pedidos** muestra los pedidos que llegan por el bot de WhatsApp
de la tienda: el cliente pide un producto, confirma, y el pedido aparece
aquí como pendiente, con su nombre, su número (enlace directo a su chat) y
el total en USD y Bs.

- **Aceptar**: registra la venta (método "WhatsApp") y descuenta el stock,
  juntos, como al generar un recibo. Si falta stock o el producto ya no
  está en el catálogo, no se acepta nada.
- **Rechazar**: elimina el pedido sin registrar venta; el stock no cambia.

Los pedidos se sincronizan como una sección más (`orders`). El bot los
registra con la función `sync_add_order` (ver `supabase/migration-003-orders.sql`).

## Límites de esta versión

- La sincronización entre dispositivos existe, pero requiere tu propio proyecto
  de Supabase (gratis). La sincronización en vivo fue verificada contra un
  proyecto real el 30 de noviembre de 2026.
- No envía mensajes por sí sola: abre WhatsApp para que confirmes el chat y el
  envío.
- No hay cuentas de usuario.
