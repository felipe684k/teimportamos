import { describe, expect, it, vi } from "vitest";
import { handleKeepalive } from "./keepalive";

const req = (method = "GET") => new Request("https://x.test/api/keepalive", { method });

describe("handleKeepalive", () => {
  it("consulta la base y no se cachea", async () => {
    const ping = vi.fn(async () => ({ error: null }));
    const res = await handleKeepalive(req(), ping);
    expect(ping).toHaveBeenCalledOnce();
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe("no-store");
  });

  it("avisa con 503 si la base falla, sin mostrar el detalle", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    const res = await handleKeepalive(req(), async () => ({ error: { message: "detalle interno" } }));
    expect(res.status).toBe(503);
    expect(await res.text()).not.toContain("detalle interno");
  });

  it("rechaza otros métodos sin tocar la base", async () => {
    const ping = vi.fn(async () => ({ error: null }));
    expect((await handleKeepalive(req("POST"), ping)).status).toBe(405);
    expect(ping).not.toHaveBeenCalled();
  });
});
