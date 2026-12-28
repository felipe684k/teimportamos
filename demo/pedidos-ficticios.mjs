/**
 * Carga pedidos INVENTADOS para que el panel de la demo tenga movimiento.
 *
 *   node demo/pedidos-ficticios.mjs
 *
 * Ningún dato es de una persona real: emails de example.com, DNI y teléfonos con ceros.
 * Se puede correr más de una vez: los códigos son fijos y las filas se actualizan.
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createClient } from "@supabase/supabase-js";

const envFile = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", ".env");
if (fs.existsSync(envFile)) process.loadEnvFile(envFile);
const url = process.env.SUPABASE_URL ?? "";
const clave = process.env.SUPABASE_SERVICE_ROLE_KEY ?? "";
if (!url || !clave || url.includes("dybzgnmghisqapdzgknv")) {
  console.error("Falta configurar .env, o apunta al Supabase del negocio. No se escribió nada.");
  process.exit(1);
}
const db = createClient(url, clave, { auth: { persistSession: false } });

const CLIENTES = [
  ["Lucía Fernández", "Santa Fe", "Rosario", "2000"],
  ["Martín Gómez", "Buenos Aires", "La Plata", "1900"],
  ["Camila Rodríguez", "Córdoba", "Córdoba", "5000"],
  ["Joaquín Pérez", "Mendoza", "Godoy Cruz", "5501"],
  ["Valentina López", "Entre Ríos", "Paraná", "3100"],
  ["Tomás Díaz", "Tucumán", "San Miguel de Tucumán", "4000"],
  ["Sofía Romero", "Neuquén", "Neuquén", "8300"],
  ["Nicolás Sosa", "Salta", "Salta", "4400"],
  ["Agustina Torres", "Buenos Aires", "Mar del Plata", "7600"],
  ["Franco Ruiz", "Chaco", "Resistencia", "3500"],
  ["Milagros Acosta", "Misiones", "Posadas", "3300"],
  ["Bruno Medina", "Río Negro", "Bariloche", "8400"],
];
const CANTIDADES = [1, 2, 3, 5, 6, 10, 12];
const TOTAL_PEDIDOS = 36;
const DESCUENTO_TRANSFERENCIA = 0.07;
const HOY = Date.UTC(2026, 11, 27, 23);
const HORA = 3_600_000;

// Generador con semilla fija: siempre salen los mismos pedidos
let semilla = 20261206;
const azar = (n) => {
  semilla = (semilla * 48271) % 2147483647;
  return semilla % n;
};

const { data: productos, error: errorProductos } = await db
  .from("products")
  .select("id,nombre,precio")
  .neq("stock", "NO")
  .order("id");
if (errorProductos) throw new Error(errorProductos.message);
const vendibles = productos
  .map((p) => ({ id: p.id, nombre: p.nombre, precio: Number(String(p.precio ?? "").replace(/\D/g, "")) }))
  .filter((p) => p.precio >= 1000 && p.precio <= 400000);

const pedidos = Array.from({ length: TOTAL_PEDIDOS }, (_, i) => {
  const c = azar(CLIENTES.length);
  const [nombre, provincia, ciudad, codigo_postal] = CLIENTES[c];
  const numero = String(c + 1).padStart(2, "0");
  const elegidos = new Map();
  for (let k = 1 + azar(3); k > 0; k--) {
    const p = vendibles[azar(vendibles.length)];
    elegidos.set(p.id, p);
  }
  const items = [...elegidos.values()].map((p) => ({
    nombre: p.nombre.slice(0, 120),
    qty: CANTIDADES[azar(CANTIDADES.length)],
    unitPrice: p.precio,
    productId: p.id,
  }));
  const transferencia = azar(5) < 3;
  const lista = items.reduce((a, it) => a + it.qty * it.unitPrice, 0);
  // Los más nuevos quedan pendientes; el resto, casi todos pagados
  const pendiente = i < 5 || azar(8) === 0;
  return {
    order_code: `DEMO-${String(TOTAL_PEDIDOS - i).padStart(4, "0")}`,
    user_id: null,
    nombre,
    dni: `000000${numero}`,
    telefono: `11000000${numero}`,
    email: `cliente${numero}@example.com`,
    provincia,
    ciudad,
    codigo_postal,
    transporte: azar(3) ? "Correo Argentino" : "Andreani",
    sucursal_correo: `Sucursal ${ciudad} (demo)`,
    items,
    total: transferencia ? Math.round(lista * (1 - DESCUENTO_TRANSFERENCIA)) : lista,
    metodo_pago: transferencia ? "transferencia" : "mercadopago",
    estado: pendiente ? "pendiente" : "pagado",
    created_at: new Date(HOY - (i * 52 + azar(40)) * HORA).toISOString(),
  };
});

const { error } = await db.from("orders").upsert(pedidos, { onConflict: "order_code" });
if (error) throw new Error(error.message);
const cuenta = (f) => pedidos.filter(f).length;
console.log({
  pedidos: pedidos.length,
  pagados: cuenta((p) => p.estado === "pagado"),
  pendientes: cuenta((p) => p.estado === "pendiente"),
  transferencia: cuenta((p) => p.metodo_pago === "transferencia"),
  mercadopago: cuenta((p) => p.metodo_pago === "mercadopago"),
  montoMinimo: Math.min(...pedidos.map((p) => p.total)),
  montoMaximo: Math.max(...pedidos.map((p) => p.total)),
  desde: pedidos.at(-1).created_at.slice(0, 10),
  hasta: pedidos[0].created_at.slice(0, 10),
});
