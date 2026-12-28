/**
 * Carga el catálogo y las fotos de la demo en un Supabase PROPIO.
 *
 *   node demo/importar.mjs
 *
 * Lee SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY del archivo .env de la raíz (no se sube a git).
 * Se puede correr más de una vez: actualiza las filas y saltea las fotos ya subidas.
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createClient } from "@supabase/supabase-js";
import sharp from "sharp";

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const FOTOS = path.join(AQUI, "fotos");
// Proyecto del negocio: este script nunca tiene que escribir ahí
const PROYECTO_DEL_NEGOCIO = "dybzgnmghisqapdzgknv";
const EN_PARALELO = 8;
const TIPOS = {
  ".webp": "image/webp",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".png": "image/png",
  ".gif": "image/gif",
  ".avif": "image/avif",
};

const envFile = path.join(AQUI, "..", ".env");
if (fs.existsSync(envFile)) process.loadEnvFile(envFile);
const url = (process.env.SUPABASE_URL ?? "").replace(/\/+$/, "");
const clave = process.env.SUPABASE_SERVICE_ROLE_KEY ?? "";
if (!url || !clave) {
  console.error("Faltan SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY en .env");
  process.exit(1);
}
if (url.includes(PROYECTO_DEL_NEGOCIO)) {
  console.error("Ese es el Supabase del negocio. Usá uno propio. No se escribió nada.");
  process.exit(1);
}

const db = createClient(url, clave, { auth: { persistSession: false } });

function leer(tabla) {
  const texto = fs.readFileSync(path.join(AQUI, "datos", `${tabla}.json`), "utf8");
  return JSON.parse(texto.replaceAll("{{STORAGE}}", `${url}/storage/v1/object/public`));
}

async function cargar(tabla, onConflict) {
  const filas = leer(tabla);
  const { error } = await db.from(tabla).upsert(filas, { onConflict });
  if (error) throw new Error(`${tabla}: ${error.message}`);
  console.log(`${tabla}: ${filas.length} filas`);
}

async function subir(bucket, destino, contenido, contentType) {
  const { error } = await db.storage
    .from(bucket)
    .upload(destino, contenido, { contentType, cacheControl: "31536000", upsert: false });
  if (error && !/exists|duplicate/i.test(error.message)) throw new Error(error.message);
}

/** Sube la foto y sus miniaturas con las rutas que espera src/lib/thumb-paths.ts */
async function subirFoto(relativa) {
  const [bucket, ...resto] = relativa.split(path.sep);
  const destino = resto.join("/");
  const carpeta = path.posix.dirname(destino);
  const nombre = path.posix.basename(destino);
  const original = fs.readFileSync(path.join(FOTOS, relativa));
  const tipo = TIPOS[path.extname(nombre).toLowerCase()] ?? "image/webp";
  await subir(bucket, destino, original, tipo);
  for (const [sub, px] of [
    ["thumbnails", 160],
    ["thumbnails-md", 320],
  ]) {
    const mini = await sharp(original)
      .rotate()
      .resize({ width: px, height: px, fit: "inside", withoutEnlargement: true })
      .webp({ quality: 80, effort: 4 })
      .toBuffer();
    await subir(bucket, `${carpeta}/${sub}/${nombre}`, mini, "image/webp");
  }
}

// products antes que product_variants (clave foránea)
await cargar("products", "id");
await cargar("product_variants", "id");
await cargar("banners", "id");
await cargar("site_config", "clave");

const { data: buckets, error: errorBuckets } = await db.storage.listBuckets();
if (errorBuckets) throw new Error(errorBuckets.message);
for (const bucket of fs.readdirSync(FOTOS)) {
  if (buckets.some((b) => b.name === bucket)) continue;
  const { error } = await db.storage.createBucket(bucket, { public: true });
  if (error) throw new Error(`bucket ${bucket}: ${error.message}`);
}

const fotos = fs
  .readdirSync(FOTOS, { recursive: true, withFileTypes: true })
  .filter((e) => e.isFile())
  .map((e) => path.relative(FOTOS, path.join(e.parentPath, e.name)));
const pendientes = [...fotos];
const fallas = [];
let listas = 0;
await Promise.all(
  Array.from({ length: EN_PARALELO }, async () => {
    for (let f = pendientes.pop(); f; f = pendientes.pop()) {
      try {
        await subirFoto(f);
      } catch (e) {
        fallas.push(`${f}: ${e.message}`);
      }
      if (++listas % 100 === 0) console.log(`fotos: ${listas}/${fotos.length}`);
    }
  }),
);
console.log(`fotos: ${fotos.length - fallas.length}/${fotos.length} subidas`);
if (fallas.length) {
  console.error(fallas.join("\n"));
  process.exitCode = 1;
}
