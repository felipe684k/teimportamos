/**
 * GET /api/keepalive — consulta mínima a la base.
 *
 * El plan gratis de Supabase pausa los proyectos sin actividad. Vercel llama a esta ruta una vez
 * por día (ver "schedules" en vercel.json). Es de solo lectura, usa la clave pública y no devuelve datos.
 */
type PingDb = () => Promise<{ error: { message: string } | null }>;

async function pingBanners(): ReturnType<PingDb> {
  const { supabase } = await import("@/integrations/supabase/client");
  const { error } = await supabase.from("banners").select("id").limit(1);
  return { error };
}

export async function handleKeepalive(
  request: Request,
  ping: PingDb = pingBanners,
): Promise<Response> {
  const headers = { "Cache-Control": "no-store", "X-Robots-Tag": "noindex" };
  if (request.method !== "GET") {
    return Response.json({ ok: false }, { status: 405, headers: { ...headers, Allow: "GET" } });
  }
  try {
    const { error } = await ping();
    if (!error) return Response.json({ ok: true }, { headers });
    console.error("[keepalive] la base respondió con error:", error.message);
  } catch (err) {
    console.error("[keepalive] no se pudo consultar la base:", err);
  }
  return Response.json({ ok: false }, { status: 503, headers });
}
