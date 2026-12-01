import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { MemoryRouter } from "react-router-dom";
import { describe, expect, it, vi } from "vitest";
import { createTerminalApi, terminalPath } from "../../features/terminals/api";
import type { TerminalIdentity } from "../../features/terminals/api";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { PairPage } from "./PairPage";
import { TabletShell } from "./TabletShell";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const identity: TerminalIdentity = {
  terminal_id: "t1", name: "Tablet mesa 7",
  company: { id: "c1", name: "Sabor da Casa", logo_url: null },
  establishment: { id: "e1", name: "Centro" },
  table: { id: "m7", identification: "07", room_name: "Salão" },
};

describe("terminal identity client", () => {
  it("uses the HttpOnly cookie (same-origin) and never sends a bearer token", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, identity));
    const status = await createTerminalApi(fetchFn).current();
    expect(status).toEqual({ paired: true, identity });
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(terminalPath);
    expect(init?.credentials).toBe("same-origin");
    expect(init?.cache).toBe("no-store");
    expect(JSON.stringify(init?.headers)).not.toMatch(/authorization/i);
  });
  it("treats missing or revoked credentials as unpaired", async () => {
    await expect(createTerminalApi(async () => json(401, { error: "invalid_terminal" })).current())
      .resolves.toEqual({ paired: false });
    await expect(createTerminalApi(async () => json(404, { error: "not_found" })).current())
      .resolves.toEqual({ paired: false });
  });
  it("distinguishes network failures and server errors from an unpaired tablet", async () => {
    await expect(createTerminalApi(async () => { throw new TypeError("network"); }).current())
      .rejects.toMatchObject({ status: 0, code: "offline" });
    await expect(createTerminalApi(async () => json(500, { error: "internal_error" })).current())
      .rejects.toMatchObject({ status: 500, code: "internal_error" });
  });
});

describe("tablet screens", () => {
  const render = (node: ReactNode, mode: "light" | "dark" = "light") => renderToStaticMarkup(
    <MemoryRouter><ThemeProvider theme={createAppTheme(mode)}>{node}</ThemeProvider></MemoryRouter>);

  it("pair page asks for staff help and shows device status without consumer login", () => {
    const markup = render(<PairPage online={false} version="0.1.0"
      install={{ canInstall: true, installed: false, install: async () => {} }}
      pairing={{ pending: false, error: "Código expirado.", submit: () => {} }} />);
    expect(markup).toContain("Tablet não vinculado");
    expect(markup).toContain("Sem conexão");
    expect(markup).toContain("Instalar aplicativo");
    expect(markup).not.toMatch(/senha|password/i);
    expect(markup).toContain("Código de pareamento");
    expect(markup).toContain('role="alert"');
    expect(markup).toContain("Código expirado.");
    expect(markup).not.toContain("Conexão sem HTTPS");
  });
  it("pair page warns when opened without HTTPS on the network", () => {
    const markup = render(<PairPage online version="0.1.0" secure={false}
      install={{ canInstall: false, installed: false, install: async () => {} }}
      pairing={{ pending: false, error: "", submit: () => {} }} />);
    expect(markup).toContain("Conexão sem HTTPS");
    expect(markup).toContain("Rede e tablets");
  });
  it("shell identifies company, establishment and table, with touch navigation", () => {
    for (const mode of ["light", "dark"] as const) {
      const markup = render(<TabletShell identity={identity} path="/tablet/orders" online theme={mode}
        onToggleTheme={() => {}} onNavigate={() => {}}><p>conteúdo</p></TabletShell>, mode);
      expect(markup).toContain("Sabor da Casa");
      expect(markup).toContain("Centro");
      expect(markup).toContain("Mesa 07");
      expect(markup).toContain("Cardápio");
      expect(markup).toContain("Meus pedidos");
      expect(markup).toContain("Minha conta");
      expect(markup).not.toContain("Sem conexão");
    }
  });
  it("shell warns when the connection drops", () => {
    const markup = render(<TabletShell identity={identity} path="/tablet/menu" online={false} theme="light"
      onToggleTheme={() => {}} onNavigate={() => {}}><p /></TabletShell>);
    expect(markup).toContain("Sem conexão com o servidor");
  });
});
