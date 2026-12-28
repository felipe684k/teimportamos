-- Esquema completo para un proyecto de Supabase NUEVO y vacío (portfolio).
-- Junta supabase/migrations en orden + las columnas que en producción se agregaron a mano.
-- Pegar entero en Supabase > SQL Editor y ejecutar UNA sola vez.

CREATE EXTENSION IF NOT EXISTS pg_cron;

-- ===== 20260813013243_3f31e02f-4af3-4136-86e7-7b40fbdad65e.sql
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users ON DELETE CASCADE,
  nombre text NOT NULL DEFAULT '',
  dni text NOT NULL DEFAULT '',
  telefono text NOT NULL DEFAULT '',
  provincia text NOT NULL DEFAULT '',
  ciudad text NOT NULL DEFAULT '',
  codigo_postal text NOT NULL DEFAULT '',
  sucursal_correo text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "profiles_select_own" ON public.profiles FOR SELECT TO authenticated USING (id = auth.uid());
CREATE POLICY "profiles_insert_own" ON public.profiles FOR INSERT TO authenticated WITH CHECK (id = auth.uid());
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid());

CREATE TABLE public.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_code text NOT NULL UNIQUE,
  user_id uuid REFERENCES auth.users ON DELETE SET NULL,
  nombre text NOT NULL DEFAULT '',
  dni text NOT NULL DEFAULT '',
  telefono text NOT NULL DEFAULT '',
  email text NOT NULL DEFAULT '',
  provincia text NOT NULL DEFAULT '',
  ciudad text NOT NULL DEFAULT '',
  codigo_postal text NOT NULL DEFAULT '',
  sucursal_correo text NOT NULL DEFAULT '',
  items jsonb NOT NULL DEFAULT '[]'::jsonb,
  total numeric NOT NULL DEFAULT 0,
  metodo_pago text NOT NULL DEFAULT 'mercadopago',
  estado text NOT NULL DEFAULT 'pendiente',
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.orders TO authenticated;
GRANT ALL ON public.orders TO service_role;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

CREATE POLICY "orders_select_own" ON public.orders FOR SELECT TO authenticated USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, nombre, dni, telefono, provincia, ciudad, codigo_postal, sucursal_correo)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'nombre', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'dni', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'telefono', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'provincia', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'ciudad', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'codigo_postal', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'sucursal_correo', '')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ===== 20260813013300_16750fac-843d-4d50-847f-53052149322e.sql
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

-- ===== 20260815020210_66045052-0203-4584-9e7b-ce4801c99949.sql
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS transporte text NOT NULL DEFAULT 'Correo Argentino';
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS transporte text NOT NULL DEFAULT 'Correo Argentino';

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  INSERT INTO public.profiles (id, nombre, dni, telefono, provincia, ciudad, codigo_postal, transporte, sucursal_correo)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'nombre', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'dni', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'telefono', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'provincia', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'ciudad', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'codigo_postal', ''),
    COALESCE(NULLIF(NEW.raw_user_meta_data ->> 'transporte', ''), 'Correo Argentino'),
    COALESCE(NEW.raw_user_meta_data ->> 'sucursal_correo', '')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$function$;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
GRANT SELECT, INSERT, UPDATE ON public.orders TO authenticated;
GRANT ALL ON public.orders TO service_role;

DROP POLICY IF EXISTS orders_insert_own ON public.orders;
CREATE POLICY orders_insert_own ON public.orders FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());


-- ===== 20260819150000_add_persistent_cart.sql
CREATE TABLE public.cart_items (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  item_id text NOT NULL,
  product_id text,
  nombre text NOT NULL,
  qty integer NOT NULL CHECK (qty > 0),
  unit_price numeric NOT NULL CHECK (unit_price >= 0),
  imagen text,
  categoria text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, item_id)
);

ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY cart_items_select_own ON public.cart_items
  FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY cart_items_insert_own ON public.cart_items
  FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY cart_items_update_own ON public.cart_items
  FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY cart_items_delete_own ON public.cart_items
  FOR DELETE TO authenticated USING (user_id = auth.uid());

GRANT SELECT, INSERT, UPDATE, DELETE ON public.cart_items TO authenticated;
GRANT ALL ON public.cart_items TO service_role;


-- ===== 20260819170200_create_store_tables.sql
CREATE TABLE IF NOT EXISTS public.products (
  id text PRIMARY KEY,
  nombre text NOT NULL,
  categoria text,
  precio text,
  precio_oferta text,
  imagen_url text,
  descripcion text,
  destacado text,
  oferta text,
  stock text,
  descuento text,
  metadata jsonb DEFAULT '{}'::jsonb
);

ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS products_select_all ON public.products;
CREATE POLICY products_select_all ON public.products FOR SELECT USING (true);
GRANT SELECT ON public.products TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.products TO authenticated;
GRANT ALL ON public.products TO service_role;

CREATE TABLE IF NOT EXISTS public.banners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  titulo text NOT NULL,
  subtitulo text,
  imagen_url text,
  link text,
  activo text,
  precio text
);

ALTER TABLE public.banners ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS banners_select_all ON public.banners;
CREATE POLICY banners_select_all ON public.banners FOR SELECT USING (true);
GRANT SELECT ON public.banners TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.banners TO authenticated;
GRANT ALL ON public.banners TO service_role;

CREATE TABLE IF NOT EXISTS public.site_config (
  clave text PRIMARY KEY,
  valor text
);

ALTER TABLE public.site_config ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS site_config_select_all ON public.site_config;
CREATE POLICY site_config_select_all ON public.site_config FOR SELECT USING (true);
GRANT SELECT ON public.site_config TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.site_config TO authenticated;
GRANT ALL ON public.site_config TO service_role;

NOTIFY pgrst, 'reload schema';


-- ===== 20260819190000_add_binance_price_sync.sql
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS precio_usd numeric(14, 6),
  ADD COLUMN IF NOT EXISTS precio_oferta_usd numeric(14, 6),
  ADD COLUMN IF NOT EXISTS precio_actualizado_en timestamptz;

CREATE TABLE IF NOT EXISTS public.pricing_settings (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  enabled boolean NOT NULL DEFAULT true,
  source text NOT NULL DEFAULT 'binance_p2p_usdt_ars',
  markup_percentage numeric(7, 3) NOT NULL DEFAULT 0,
  rounding_increment integer NOT NULL DEFAULT 10 CHECK (rounding_increment > 0),
  last_rate numeric(14, 4),
  last_rate_at timestamptz,
  last_source_payload jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.pricing_settings (id, rounding_increment)
VALUES (true, 10)
ON CONFLICT (id) DO UPDATE SET rounding_increment = EXCLUDED.rounding_increment;

ALTER TABLE public.pricing_settings ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.pricing_settings TO service_role;

COMMENT ON COLUMN public.products.precio_usd IS 'Precio base en USDT. Si está vacío, el primer sync lo calcula a partir del precio actual en ARS.';
COMMENT ON COLUMN public.products.precio_oferta_usd IS 'Precio de oferta base en USDT. Si está vacío, el primer sync lo calcula a partir del precio de oferta actual en ARS.';
COMMENT ON COLUMN public.pricing_settings.rounding_increment IS 'El precio final siempre se redondea hacia arriba a este múltiplo en ARS.';


-- ===== 20260819191000_set_price_rounding_to_10.sql
UPDATE public.pricing_settings
SET rounding_increment = 10,
    updated_at = now()
WHERE id = true;


-- ===== 20260819192000_add_offer_usd_price.sql
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS precio_oferta_usd numeric(14, 6);

COMMENT ON COLUMN public.products.precio_oferta_usd IS 'Precio de oferta base en USDT. Si está vacío, el primer sync lo calcula a partir del precio de oferta actual en ARS.';


-- ===== 20260820100000_add_product_color_variants.sql
-- Variantes opcionales de color. Un producto sin registros en esta tabla se
-- comporta exactamente igual que hasta ahora.
CREATE TABLE IF NOT EXISTS public.product_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id text NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  color text NOT NULL CHECK (btrim(color) <> ''),
  precio numeric NOT NULL CHECK (precio >= 0),
  stock text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (product_id, color)
);

CREATE INDEX IF NOT EXISTS product_variants_product_id_idx
  ON public.product_variants(product_id);

ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;

CREATE POLICY product_variants_select_all ON public.product_variants
  FOR SELECT USING (true);

GRANT SELECT ON public.product_variants TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.product_variants TO authenticated;
GRANT ALL ON public.product_variants TO service_role;

COMMENT ON TABLE public.product_variants IS
  'Colores opcionales por producto. precio es el precio final de esa variante en ARS.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260820100100_add_variant_fields_to_cart.sql
ALTER TABLE public.cart_items
  ADD COLUMN IF NOT EXISTS base_price numeric,
  ADD COLUMN IF NOT EXISTS variant_id uuid REFERENCES public.product_variants(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS variant_color text;

NOTIFY pgrst, 'reload schema';


-- ===== 20260820100200_add_image_to_product_variants.sql
ALTER TABLE public.product_variants
  ADD COLUMN IF NOT EXISTS imagen_url text;

COMMENT ON COLUMN public.product_variants.imagen_url IS
  'Imagen específica de la variante. Si está vacía, se usa la imagen principal del producto.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260820100400_add_default_color_to_products.sql
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS color_predeterminado text;

COMMENT ON COLUMN public.products.color_predeterminado IS
  'Color inicial del producto. Si es NULL, el producto no usa variantes de color.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260820100500_add_usd_price_to_product_variants.sql
ALTER TABLE public.product_variants
  ADD COLUMN IF NOT EXISTS precio_usd numeric(14, 6),
  ADD COLUMN IF NOT EXISTS precio_actualizado_en timestamptz;

COMMENT ON COLUMN public.product_variants.precio_usd IS
  'Precio base de la variante en USDT. El sincronizador actualiza precio en ARS cada 15 minutos.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260821000000_add_ventas_semana_to_products.sql
-- Agrega el contador de ventas semanales a la tabla products.
-- La función refresh_ventas_semana() parsea el JSONB items de orders
-- y matchea por nombre (único campo disponible en el JSON de pedidos).
-- pg_cron la ejecuta cada hora automáticamente.

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS ventas_semana integer NOT NULL DEFAULT 0;

COMMENT ON COLUMN public.products.ventas_semana IS
  'Unidades vendidas en los últimos 7 días. Se actualiza automáticamente cada hora vía pg_cron.';

-- ─── Función que recalcula las ventas semanales ─────────────────────────────
CREATE OR REPLACE FUNCTION public.refresh_ventas_semana()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Resetea todos a 0 antes de recalcular
  UPDATE public.products SET ventas_semana = 0;

  -- Suma qty de cada item en órdenes de los últimos 7 días (excluye canceladas)
  UPDATE public.products p
  SET ventas_semana = agg.total_qty
  FROM (
    SELECT
      item ->> 'nombre' AS nombre,
      SUM((item ->> 'qty')::integer) AS total_qty
    FROM public.orders o,
         jsonb_array_elements(o.items) AS item
    WHERE o.created_at >= now() - interval '7 days'
      AND o.estado = 'pagado'
      AND (item ->> 'qty') IS NOT NULL
      AND (item ->> 'nombre') IS NOT NULL
    GROUP BY item ->> 'nombre'
  ) agg
  WHERE trim(lower(p.nombre)) = trim(lower(agg.nombre));
END;
$$;

GRANT EXECUTE ON FUNCTION public.refresh_ventas_semana() TO service_role;

-- ─── Cron job: cada hora en el minuto 5 ────────────────────────────────────
SELECT cron.schedule(
  'refresh-ventas-semana-hourly',
  '5 * * * *',
  'SELECT public.refresh_ventas_semana();'
);


-- ===== 20260822000000_fix_ventas_semana_match.sql
-- Mejora la funcion refresh_ventas_semana para matchear por productId (campo nuevo en items)
-- y como fallback por prefijo del nombre del producto (para ordenes antiguas sin productId).
--
-- Problema anterior: los items del carrito tienen nombre como
-- "After shave Azul (Presentacion: 100 ml)" o "Zapatilla Nike Azul (Talle: 42)"
-- que nunca matcheaban exactamente con p.nombre = "After shave Azul".
--
-- Solucion:
--   1. Primer intento: match por (item->>'productId') = p.id::text  (ordenes nuevas)
--   2. Fallback:       match cuando p.nombre es prefijo del nombre del item (ordenes antiguas)

CREATE OR REPLACE FUNCTION public.refresh_ventas_semana()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $func$
BEGIN
  -- Resetea todos a 0 antes de recalcular
  UPDATE public.products SET ventas_semana = 0;

  -- PASO 1: match por productId (campo explicito guardado en el JSON del item)
  UPDATE public.products p
  SET ventas_semana = ventas_semana + agg.total_qty
  FROM (
    SELECT
      item->>'productId' AS product_id,
      SUM((item->>'qty')::integer) AS total_qty
    FROM public.orders o,
         jsonb_array_elements(o.items) AS item
    WHERE o.created_at >= now() - interval '7 days'
      AND o.estado = 'pagado'
      AND (item->>'qty') IS NOT NULL
      AND (item->>'productId') IS NOT NULL
      AND (item->>'productId') <> ''
    GROUP BY item->>'productId'
  ) agg
  WHERE p.id::text = agg.product_id;

  -- PASO 2: fallback por prefijo de nombre (ordenes sin productId para no doble contar)
  UPDATE public.products p
  SET ventas_semana = ventas_semana + agg.total_qty
  FROM (
    SELECT
      item->>'nombre' AS nombre_item,
      SUM((item->>'qty')::integer) AS total_qty
    FROM public.orders o,
         jsonb_array_elements(o.items) AS item
    WHERE o.created_at >= now() - interval '7 days'
      AND o.estado = 'pagado'
      AND (item->>'qty') IS NOT NULL
      AND (item->>'nombre') IS NOT NULL
      AND (
        (item->>'productId') IS NULL
        OR (item->>'productId') = ''
      )
    GROUP BY item->>'nombre'
  ) agg
  WHERE trim(lower(agg.nombre_item)) LIKE (trim(lower(p.nombre)) || '%')
    AND trim(lower(agg.nombre_item)) != '';
END;
$func$;

GRANT EXECUTE ON FUNCTION public.refresh_ventas_semana() TO service_role;


-- ===== 20260823000000_apply_7pct_surcharge_to_precio_usd.sql
-- Aplica un recargo del 7% al campo precio_usd de todos los productos existentes
-- y tambien al precio_oferta_usd cuando exista.
-- Se redondea a 2 decimales.

UPDATE public.products
SET precio_usd = ROUND(precio_usd * 1.07, 2)
WHERE precio_usd IS NOT NULL AND precio_usd > 0;

UPDATE public.products
SET precio_oferta_usd = ROUND(precio_oferta_usd * 1.07, 2)
WHERE precio_oferta_usd IS NOT NULL AND precio_oferta_usd > 0;


-- ===== 20260825150000_add_precio_base_and_moneda_base.sql
-- Agrega campos de precio base y moneda base a products y product_variants
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS precio_base numeric(14, 4),
  ADD COLUMN IF NOT EXISTS moneda_base text DEFAULT 'USD',
  ADD COLUMN IF NOT EXISTS precio_oferta_base numeric(14, 4),
  ADD COLUMN IF NOT EXISTS moneda_oferta_base text;

ALTER TABLE public.product_variants
  ADD COLUMN IF NOT EXISTS precio_base numeric(14, 4),
  ADD COLUMN IF NOT EXISTS moneda_base text DEFAULT 'USD';

-- Actualización retroactiva de productos existentes:
-- 1. Si tienen precio_usd, calculamos precio_base = precio_usd / 1.07 (redondeado a 2 decimales)
UPDATE public.products
SET
  precio_base = ROUND(precio_usd / 1.07, 2),
  moneda_base = 'USD'
WHERE precio_usd IS NOT NULL AND precio_usd > 0;

-- 2. Si tienen precio_oferta_usd, calculamos precio_oferta_base
UPDATE public.products
SET
  precio_oferta_base = ROUND(precio_oferta_usd / 1.07, 2),
  moneda_oferta_base = 'USD'
WHERE precio_oferta_usd IS NOT NULL AND precio_oferta_usd > 0;

-- 3. Si solo tenían precio en ARS sin USD
UPDATE public.products
SET
  precio_base = ROUND(CAST(REGEXP_REPLACE(precio, '[^\d]', '', 'g') AS numeric) / 1.07, 0),
  moneda_base = 'ARS'
WHERE (precio_usd IS NULL OR precio_usd = 0)
  AND precio IS NOT NULL
  AND REGEXP_REPLACE(precio, '[^\d]', '', 'g') <> '';

-- 4. Variantes de producto existentes
UPDATE public.product_variants
SET
  precio_base = ROUND(precio_usd / 1.07, 2),
  moneda_base = 'USD'
WHERE precio_usd IS NOT NULL AND precio_usd > 0;

UPDATE public.product_variants
SET
  precio_base = ROUND(precio / 1.07, 0),
  moneda_base = 'ARS'
WHERE (precio_usd IS NULL OR precio_usd = 0)
  AND precio IS NOT NULL AND precio > 0;

COMMENT ON COLUMN public.products.precio_base IS 'Precio base ingresado por el administrador sin recargo.';
COMMENT ON COLUMN public.products.moneda_base IS 'Moneda del precio base ingresado (USD o ARS).';
COMMENT ON COLUMN public.product_variants.precio_base IS 'Precio base de la variante sin recargo.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260830210000_add_pricing_fields_to_banners.sql
-- Agrega campos de precios a banners (ofertas del día / combos)
ALTER TABLE public.banners
  ADD COLUMN IF NOT EXISTS precio_base numeric(14, 4),
  ADD COLUMN IF NOT EXISTS moneda_base text DEFAULT 'USD',
  ADD COLUMN IF NOT EXISTS precio_usd numeric(14, 4),
  ADD COLUMN IF NOT EXISTS precio_actualizado_en timestamptz;

-- Para banners existentes que tienen precio en ARS:
UPDATE public.banners
SET
  precio_base = ROUND(CAST(REGEXP_REPLACE(precio, '[^\d]', '', 'g') AS numeric) / 1.07, 0),
  moneda_base = 'ARS'
WHERE precio IS NOT NULL
  AND REGEXP_REPLACE(precio, '[^\d]', '', 'g') <> ''
  AND (precio_base IS NULL OR precio_base = 0);

COMMENT ON COLUMN public.banners.precio_base IS 'Precio base del combo/oferta ingresado por el administrador sin recargo.';
COMMENT ON COLUMN public.banners.moneda_base IS 'Moneda del precio base del combo/oferta (USD o ARS).';
COMMENT ON COLUMN public.banners.precio_usd IS 'Precio en USD del combo con recargo incluido.';

NOTIFY pgrst, 'reload schema';


-- ===== 20260831230000_add_coupons_system.sql
CREATE TABLE IF NOT EXISTS public.coupon_usages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES auth.users ON DELETE SET NULL,
  user_email text NOT NULL DEFAULT '',
  coupon_code text NOT NULL,
  order_code text NOT NULL,
  discount_amount numeric NOT NULL DEFAULT 0,
  used_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.coupon_usages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS coupon_usages_select_own ON public.coupon_usages;
CREATE POLICY coupon_usages_select_own ON public.coupon_usages FOR SELECT TO authenticated USING (user_id = auth.uid());
GRANT SELECT ON public.coupon_usages TO authenticated;
GRANT ALL ON public.coupon_usages TO service_role;

INSERT INTO public.site_config (clave, valor)
VALUES
  ('promo_cupon_activo', 'SI'),
  ('promo_cupon_codigo', 'TEIMPORTAMOS'),
  ('promo_cupon_descuento_pct', '5')
ON CONFLICT (clave) DO NOTHING;

NOTIFY pgrst, 'reload schema';


-- ===== 20260903180000_add_newsletter_campaigns.sql
-- Migración: Sistema de Campañas de Email y Desuscripción
-- 1. Tabla de suscriptores
CREATE TABLE IF NOT EXISTS public.newsletter_subscribers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT UNIQUE NOT NULL,
  nombre TEXT,
  is_active BOOLEAN DEFAULT true NOT NULL,
  unsubscribe_token TEXT UNIQUE NOT NULL DEFAULT encode(gen_random_bytes(16), 'hex'),
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- 2. Tabla de campañas de email
CREATE TABLE IF NOT EXISTS public.newsletter_campaigns (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  subject TEXT NOT NULL,
  headline TEXT NOT NULL,
  content TEXT NOT NULL,
  cta_text TEXT DEFAULT 'Ver Ofertas en la Tienda' NOT NULL,
  cta_url TEXT DEFAULT 'https://teimportamosarg.com/catalogo' NOT NULL,
  coupon_code TEXT,
  status TEXT DEFAULT 'draft' NOT NULL CHECK (status IN ('draft', 'active', 'completed')),
  total_target INT DEFAULT 0 NOT NULL,
  sent_count INT DEFAULT 0 NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  completed_at TIMESTAMPTZ
);

-- 3. Tabla de registros de envíos (anti-duplicación por campaña)
CREATE TABLE IF NOT EXISTS public.newsletter_campaign_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id UUID NOT NULL REFERENCES public.newsletter_campaigns(id) ON DELETE CASCADE,
  subscriber_id UUID NOT NULL REFERENCES public.newsletter_subscribers(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  sent_at TIMESTAMPTZ DEFAULT now() NOT NULL,
  CONSTRAINT unique_campaign_subscriber UNIQUE (campaign_id, subscriber_id)
);

-- Índices para búsqueda rápida
CREATE INDEX IF NOT EXISTS idx_subscribers_active ON public.newsletter_subscribers(is_active);
CREATE INDEX IF NOT EXISTS idx_subscribers_token ON public.newsletter_subscribers(unsubscribe_token);
CREATE INDEX IF NOT EXISTS idx_campaign_logs_lookup ON public.newsletter_campaign_logs(campaign_id, subscriber_id);

-- RLS (Row Level Security)
ALTER TABLE public.newsletter_subscribers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.newsletter_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.newsletter_campaign_logs ENABLE ROW LEVEL SECURITY;

-- Políticas de lectura pública por token de desuscripción
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Allow public unsubscribe via token') THEN
    CREATE POLICY "Allow public unsubscribe via token"
      ON public.newsletter_subscribers
      FOR UPDATE
      USING (true)
      WITH CHECK (true);
  END IF;
  
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Allow public view subscriber by token') THEN
    CREATE POLICY "Allow public view subscriber by token"
      ON public.newsletter_subscribers
      FOR SELECT
      USING (true);
  END IF;
END $$;


-- ===== 20260926150000_reduce_ventas_semana_cron_frequency.sql
-- Reduce la frecuencia del cron de ventas_semana de cada hora a cada 6 horas.
-- Impacto: 24 ejecuciones/día → 4 ejecuciones/día (-83% de log ingestion por este job).
-- Los datos de ventas de los últimos 7 días no cambian significativamente en 6 horas,
-- por lo que esta reducción no afecta la experiencia del usuario.

SELECT cron.unschedule('refresh-ventas-semana-hourly');

SELECT cron.schedule(
  'refresh-ventas-semana-6h',
  '5 */6 * * *',
  'SELECT public.refresh_ventas_semana();'
);


-- ===== 20261019230000_security_hardening.sql
-- Endurecimiento de seguridad (reglas de tablas / RLS).
-- Se puede correr más de una vez sin romper nada, y saltea las tablas que no existan.

-- 0) Tabla privada de usos del cupón (migración 20260831230000, que puede no estar aplicada)
CREATE TABLE IF NOT EXISTS public.coupon_usages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES auth.users ON DELETE SET NULL,
  user_email text NOT NULL DEFAULT '',
  coupon_code text NOT NULL,
  order_code text NOT NULL,
  discount_amount numeric NOT NULL DEFAULT 0,
  used_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.coupon_usages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS coupon_usages_select_own ON public.coupon_usages;
CREATE POLICY coupon_usages_select_own ON public.coupon_usages
  FOR SELECT TO authenticated USING (user_id = auth.uid());
GRANT SELECT ON public.coupon_usages TO authenticated;
GRANT ALL ON public.coupon_usages TO service_role;
CREATE INDEX IF NOT EXISTS idx_coupon_usages_code_user ON public.coupon_usages (coupon_code, user_id);
CREATE INDEX IF NOT EXISTS idx_coupon_usages_code_email ON public.coupon_usages (coupon_code, user_email);

-- 1) Usos del cupón guardados en site_config (pública): copiarlos a coupon_usages (privada)
--    y después borrarlos de site_config. Esas filas exponían emails y números de pedido.
DO $$
DECLARE
  r record;
  parts text[];
  v_code text;
  v_ident text;
  v_payload jsonb;
  v_order text;
  v_email text;
  v_user uuid;
BEGIN
  FOR r IN SELECT clave, valor FROM public.site_config WHERE clave LIKE 'coupon\_usage\_%' LOOP
    parts := regexp_match(r.clave, '^coupon_usage_([^_]+)_(.+)$');
    CONTINUE WHEN parts IS NULL;
    v_code := upper(parts[1]);
    v_ident := parts[2];

    BEGIN
      v_payload := r.valor::jsonb;
    EXCEPTION WHEN others THEN
      v_payload := '{}'::jsonb;
    END;

    v_order := COALESCE(NULLIF(v_payload->>'orderCode', ''), 'legacy-' || v_ident);
    v_email := lower(COALESCE(NULLIF(v_payload->>'email', ''),
                              CASE WHEN v_ident LIKE '%@%' THEN v_ident ELSE '' END));
    v_user := NULL;
    IF v_ident ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
      SELECT u.id INTO v_user FROM auth.users u WHERE u.id = v_ident::uuid;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.coupon_usages cu
      WHERE cu.coupon_code = v_code
        AND (cu.order_code = v_order
             OR (v_user IS NOT NULL AND cu.user_id = v_user)
             OR (v_email <> '' AND cu.user_email = v_email))
    ) THEN
      INSERT INTO public.coupon_usages (user_id, user_email, coupon_code, order_code, discount_amount)
      VALUES (
        v_user,
        v_email,
        v_code,
        v_order,
        COALESCE(NULLIF(v_payload->>'discount', '')::numeric, 0)
      );
    END IF;
  END LOOP;
END $$;

DELETE FROM public.site_config WHERE clave LIKE 'coupon\_usage\_%';

-- 2..5) Permisos. Cada sentencia se aplica solo si la tabla existe en esta base.
DO $$
DECLARE
  stmt record;
BEGIN
  FOR stmt IN
    SELECT * FROM (VALUES
      -- 2) Newsletter: los suscriptores eran legibles y modificables por cualquiera (USING (true)).
      --    La desuscripción ya pasa por el servidor con service role.
      ('newsletter_subscribers', 'DROP POLICY IF EXISTS "Allow public unsubscribe via token" ON public.newsletter_subscribers'),
      ('newsletter_subscribers', 'DROP POLICY IF EXISTS "Allow public view subscriber by token" ON public.newsletter_subscribers'),
      ('newsletter_subscribers', 'REVOKE ALL ON public.newsletter_subscribers FROM anon, authenticated'),
      ('newsletter_campaigns', 'REVOKE ALL ON public.newsletter_campaigns FROM anon, authenticated'),
      ('newsletter_campaign_logs', 'REVOKE ALL ON public.newsletter_campaign_logs FROM anon, authenticated'),
      -- 3) Pedidos: un usuario logueado podía insertar pedidos propios con cualquier total o estado.
      --    Los pedidos los crea solo el servidor (service role). Ver los propios sigue permitido.
      ('orders', 'DROP POLICY IF EXISTS orders_insert_own ON public.orders'),
      ('orders', 'REVOKE INSERT, UPDATE, DELETE ON public.orders FROM anon, authenticated'),
      -- 4) Catálogo y configuración: solo lectura para el público.
      ('products', 'REVOKE INSERT, UPDATE, DELETE ON public.products FROM anon, authenticated'),
      ('product_variants', 'REVOKE INSERT, UPDATE, DELETE ON public.product_variants FROM anon, authenticated'),
      ('banners', 'REVOKE INSERT, UPDATE, DELETE ON public.banners FROM anon, authenticated'),
      ('site_config', 'REVOKE INSERT, UPDATE, DELETE ON public.site_config FROM anon, authenticated'),
      -- 5) Usos de cupón y precios: sin acceso público de escritura
      ('coupon_usages', 'REVOKE INSERT, UPDATE, DELETE ON public.coupon_usages FROM anon, authenticated'),
      ('pricing_settings', 'REVOKE ALL ON public.pricing_settings FROM anon, authenticated')
    ) AS t(tabla, sql)
  LOOP
    IF to_regclass('public.' || stmt.tabla) IS NOT NULL THEN
      EXECUTE stmt.sql;
    ELSE
      RAISE NOTICE 'Tabla public.% no existe: se saltea "%"', stmt.tabla, stmt.sql;
    END IF;
  END LOOP;
END $$;

NOTIFY pgrst, 'reload schema';


-- ===== 20261022230000_security_hardening_2.sql
-- Endurecimiento de seguridad (2). Se puede correr más de una vez.

-- 1) refresh_ventas_semana() es SECURITY DEFINER y por defecto cualquiera (anon) la podía ejecutar
-- como RPC, forzando un UPDATE de toda la tabla products a voluntad. Solo la usa el cron del
-- servidor (service role), así que se le quita el permiso al público.
-- Se puede correr más de una vez; si la función no existe, no hace nada.
DO $$
BEGIN
  IF to_regprocedure('public.refresh_ventas_semana()') IS NOT NULL THEN
    REVOKE EXECUTE ON FUNCTION public.refresh_ventas_semana() FROM PUBLIC, anon, authenticated;
    GRANT EXECUTE ON FUNCTION public.refresh_ventas_semana() TO service_role;
  ELSE
    RAISE NOTICE 'public.refresh_ventas_semana() no existe: nada que hacer';
  END IF;
END $$;

-- 2) El registro del último email enviado (site_config es pública) guardaba el email del cliente y el
-- número de pedido. El código nuevo lo guarda enmascarado; acá se borra el que quedó guardado.
DELETE FROM public.site_config WHERE clave IN ('last_email_success', 'last_email_error');


-- ===== 20261023180000_security_hardening_3.sql
-- Endurecimiento de seguridad (3). Se puede correr más de una vez sin romper nada.

-- 1) Tabla privada para claves y registros internos del servidor.
--    Sin políticas de RLS y sin permisos para anon/authenticated: solo la lee el service role.
CREATE TABLE IF NOT EXISTS public.app_secrets (
  clave text PRIMARY KEY,
  valor text,
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.app_secrets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.app_secrets FROM PUBLIC;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    EXECUTE 'REVOKE ALL ON public.app_secrets FROM anon';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    EXECUTE 'REVOKE ALL ON public.app_secrets FROM authenticated';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN
    EXECUTE 'GRANT ALL ON public.app_secrets TO service_role';
  END IF;
END $$;

-- 2) La clave de Resend y el registro del último email estaban en site_config, que es pública
--    (la lee cualquier visitante). Se copian a app_secrets y se borran de site_config.
--    Si ya había un valor en app_secrets (cargado desde el panel), no se pisa.
INSERT INTO public.app_secrets (clave, valor)
SELECT clave, valor
FROM public.site_config
WHERE clave IN ('resend_api_key', 'resend_from', 'last_email_success', 'last_email_error')
  AND coalesce(valor, '') <> ''
ON CONFLICT (clave) DO NOTHING;

DELETE FROM public.site_config
WHERE clave IN ('resend_api_key', 'resend_from', 'last_email_success', 'last_email_error');

-- 3) Aunque alguien vuelva a guardar algo privado en site_config, el público no lo puede leer.
--    Mismo criterio que isPrivateConfigKey() en src/lib/store.ts.
DROP POLICY IF EXISTS site_config_select_all ON public.site_config;
DROP POLICY IF EXISTS site_config_select_public ON public.site_config;
CREATE POLICY site_config_select_public ON public.site_config
  FOR SELECT
  USING (
    clave NOT LIKE 'coupon\_usage\_%'
    AND clave NOT LIKE 'last\_email\_%'
    AND clave NOT LIKE 'resend\_%'
    AND clave <> 'promo_cupon_codigo'
    AND clave !~* '(api[_-]?key|secret|token|password|passwd|private|access[_-]?key)'
  );

-- 4) Un cupón, un uso por cuenta y por email: índices únicos. El servidor registra el uso ANTES
--    de crear el pedido, así dos pedidos simultáneos no pueden usar el mismo cupón.
--    Si ya hubiera usos repetidos guardados, no se borra nada: se avisa y se saltea el índice.
DO $$
BEGIN
  IF to_regclass('public.coupon_usages') IS NULL THEN
    RAISE NOTICE 'public.coupon_usages no existe: se saltean los índices';
    RETURN;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.coupon_usages
    WHERE user_id IS NOT NULL
    GROUP BY coupon_code, user_id HAVING count(*) > 1
  ) THEN
    RAISE WARNING 'Hay usos repetidos del cupón por cuenta: no se creó uq_coupon_usages_code_user';
  ELSE
    CREATE UNIQUE INDEX IF NOT EXISTS uq_coupon_usages_code_user
      ON public.coupon_usages (coupon_code, user_id) WHERE user_id IS NOT NULL;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.coupon_usages
    WHERE user_email <> ''
    GROUP BY coupon_code, lower(user_email) HAVING count(*) > 1
  ) THEN
    RAISE WARNING 'Hay usos repetidos del cupón por email: no se creó uq_coupon_usages_code_email';
  ELSE
    CREATE UNIQUE INDEX IF NOT EXISTS uq_coupon_usages_code_email
      ON public.coupon_usages (coupon_code, lower(user_email)) WHERE user_email <> '';
  END IF;
END $$;

-- 5) TRUNCATE no respeta RLS: anon/authenticated no deben tenerlo en ninguna tabla.
--    TRIGGER y REFERENCES tampoco los necesitan.
DO $$
DECLARE
  t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
      EXECUTE format('REVOKE TRUNCATE, TRIGGER, REFERENCES ON public.%I FROM anon', t.tablename);
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
      EXECUTE format('REVOKE TRUNCATE, TRIGGER, REFERENCES ON public.%I FROM authenticated', t.tablename);
    END IF;
  END LOOP;
END $$;


-- ===== 20261103150000_set_min_units_aspiradora_yt_m2041.sql
-- Mínimo de compra propio de 15 unidades para la Mini Aspiradora YT-M2041.
-- metadata.moq_min_units reemplaza el mínimo de la categoría (ver productMinUnitsOf en src/lib/store.ts).
UPDATE public.products
SET metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object('moq_min_units', '15')
WHERE nombre ILIKE '%YT-M2041%';


-- ===== Columnas que existen en producción y no estaban en las migraciones
ALTER TABLE public.banners ADD COLUMN IF NOT EXISTS quantity_tiers text;
ALTER TABLE public.product_variants ADD COLUMN IF NOT EXISTS es_predeterminada boolean DEFAULT false;

NOTIFY pgrst, 'reload schema';

-- Demo congelada: sin ventas reales, esta tarea dejaría "Más vendidos" en cero.
SELECT cron.unschedule('refresh-ventas-semana-6h');
