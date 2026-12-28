# Versión portfolio

Copia congelada de la tienda en el commit `ff1a0c8` (6/12/2026), con base de datos propia.
Tiene login, carrito, pedidos y panel. No comparte nada con la tienda real.

## Puesta en marcha

1. Crear un proyecto **nuevo** en Supabase.
2. SQL Editor: pegar `demo/schema.sql` entero y ejecutarlo una vez.
3. Authentication > Sign In / Providers > Email: desactivar "Confirm email" (así funciona en la tienda).
4. Authentication > URL Configuration: poner la URL de Vercel en "Site URL" y `<URL>/**` en "Redirect URLs".
5. Crear `.env` en la raíz (git lo ignora) con las variables de abajo.
6. `npm install` y después `node demo/importar.mjs`: carga catálogo y fotos.
   Opcional: `node demo/pedidos-ficticios.mjs` carga pedidos inventados para el panel.
7. En Vercel, importar el repo, elegir `portfolio` como rama de producción y cargar las mismas variables.

## Variables

| Variable | Valor |
| --- | --- |
| `SUPABASE_URL`, `VITE_SUPABASE_URL` | URL del proyecto nuevo |
| `SUPABASE_PUBLISHABLE_KEY`, `VITE_SUPABASE_PUBLISHABLE_KEY` | clave publicable |
| `SUPABASE_SERVICE_ROLE_KEY` | clave secreta, solo servidor: nunca con prefijo `VITE_` |
| `VITE_SITE_URL` | URL de Vercel, sin barra final |
| `ADMIN_EMAILS`, `VITE_ADMIN_EMAILS` | email del administrador |
| `ADMIN_USER_IDS` | id de ese usuario en Supabase |

Registrar la cuenta de administrador **antes** de publicar y completar `ADMIN_USER_IDS`: como el
registro no confirma el email, si no otra persona podría registrar esa dirección y entrar al panel.

Mercado Pago (`MERCADOPAGO_ACCESS_TOKEN`, `VITE_MERCADOPAGO_PUBLIC_KEY`) es opcional: usar solo
credenciales **de prueba**. Sin `RESEND_API_KEY` no se envían emails de la tienda.

## Diferencias con la tienda real

- Los datos bancarios son ficticios.
- No hay clientes, pedidos ni suscriptores reales: los pedidos `DEMO-xxxx` son inventados.
- Los precios quedan fijos: no corre la sincronización con el dólar.

## Visita automática

El plan gratis de Supabase pausa los proyectos sin actividad. Vercel llama a `/api/keepalive` una vez
por día (`schedules` en `vercel.json`) para evitarlo.
