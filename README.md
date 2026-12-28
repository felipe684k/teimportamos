# Te Importamos · Tienda online mayorista

Tienda de productos importados con catálogo, carrito, pagos, cotizador de importaciones y panel de administración. La desarrollamos para un negocio real de Argentina. Este repositorio es mi versión de portfolio: una copia independiente, con su propia base de datos.

**[Ver la demo → teimportamos.vercel.app](https://teimportamos.vercel.app)**

> Es una demo: no se realizan ventas. Los pedidos y clientes que aparecen en las capturas son inventados.

![Catálogo con buscador y filtros por categoría](docs/capturas/catalogo.jpg)

## Mi rol

Trabajé en el proyecto de agosto a diciembre de 2026, junto a [Manuel Berasategui](https://github.com/ManuelBerasategui). Soy autor de más de 400 de los cerca de 600 commits del historial. Participé en la tienda, las reglas de precios, el panel de administración, la calculadora de importaciones, la optimización de imágenes y la seguridad.

El proyecto arrancó con una plantilla de Lovable y usamos asistentes de IA durante el desarrollo.

## Panel de administración

Solo entra la cuenta administradora, así que estas capturas muestran lo que no se ve desde la demo.

| Pedidos | Productos |
| --- | --- |
| ![Panel de pedidos con totales y filtros por medio de pago](docs/capturas/panel-pedidos.jpg) | ![Panel de productos con precios base, estado y acciones](docs/capturas/panel-productos.jpg) |

## Qué hace

- **Catálogo:** búsqueda que ignora tildes, filtros, ofertas, combos, talles y variantes con precio propio.
- **Venta mayorista:** mínimos de compra por categoría y descuentos por cantidad, configurables desde el panel.
- **Pagos:** Mercado Pago (Checkout Pro) o transferencia con descuento.
- **Calculadora de importaciones:** estima flete, impuestos y honorarios, elige avión o barco según el peso y genera una cotización para imprimir.
- **Cotización con IA:** lee capturas de una publicación de Alibaba y completa la calculadora con precios y peso.
- **Panel:** productos, combos, ofertas, pedidos y configuración del negocio.

![Calculadora de importaciones](docs/capturas/calculadora.jpg)

## Decisiones técnicas

- **El precio del navegador nunca se usa para cobrar.** El servidor identifica cada ítem en la base y recalcula el total con las mismas reglas que la tienda. Si no puede, rechaza el pedido. → [`order-pricing.ts`](src/lib/order-pricing.ts)
- **Un pago se confirma solo consultando a Mercado Pago.** El aviso del webhook no se toma como prueba: el servidor busca ese pago en la API y compara pedido y monto. → [`mp-webhook.ts`](src/lib/mp-webhook.ts), [`mp-verify.ts`](src/lib/mp-verify.ts)
- **Las fotos pasan por un proxy con caché de un año.** Se convierten a WebP, tienen miniaturas y se sirven desde la CDN de Vercel, para no agotar el tráfico de Supabase. El proxy solo acepta orígenes autorizados. → [`image-proxy.ts`](src/lib/image-proxy.ts)
- **Los permisos se deciden en el servidor.** La identidad del administrador sale del token de sesión verificado, y la base usa Row Level Security. → [`admin-auth.ts`](src/lib/admin-auth.ts)

Hay 291 tests automáticos sobre precios, pagos, imágenes y seguridad, además de análisis estático con Semgrep.

## Tecnologías

| Área | Herramientas |
| --- | --- |
| Frontend | React 19, TypeScript, TanStack Start / Router / Query, Tailwind CSS 4, Radix UI |
| Backend | Server functions de TanStack Start sobre Nitro, Zod |
| Datos | Supabase: PostgreSQL, Auth y Storage |
| Servicios | Mercado Pago, Resend, Gemini / Claude |
| Calidad | Vitest, Semgrep, ESLint |
| Hosting | Vercel |

## Qué está apagado en la demo

Mercado Pago, los emails de la tienda y la lectura de capturas con IA necesitan claves propias, que no están cargadas. El código está completo en el repositorio.

## Correrlo localmente

Hace falta Node.js 22 o superior y un proyecto de Supabase vacío.

```bash
git clone https://github.com/felipe684k/teimportamos.git
cd teimportamos
npm install
npm run dev
npm test
```

La base de datos, las variables de entorno y la carga del catálogo están explicadas en [`demo/README.md`](demo/README.md).
