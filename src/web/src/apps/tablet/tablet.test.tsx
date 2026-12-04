import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { MemoryRouter } from "react-router-dom";
import { describe, expect, it, vi } from "vitest";
import { createTerminalApi, terminalPath, sessionPath } from "../../features/terminals/api";
import type { TerminalIdentity } from "../../features/terminals/api";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { ConsumptionView, ProductionSummary } from "./AttendancePages";
import { PairPage } from "./PairPage";
import { StartPage } from "./StartPage";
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
  it("reads and starts the table session with the device cookie and CSRF (9.7)", async () => {
    const session = {
      id: "s1", attendance_id: "a1", order_number: 12, status: "open" as const, opened_at: "2026-12-01T10:00:00Z",
      employee: { id: "u1", name: "Ana" }, table: { id: "m7", identification: "07", room_name: "Salão" },
      customer_identified: false, customer_skipped: false,
    };
    const fetchFn = vi.fn(async (url: string, init?: RequestInit) =>
      url === sessionPath && init?.method === "POST"
        ? json(201, { session })
        : json(200, { session: null, required: true }));
    const api = createTerminalApi(fetchFn);
    await expect(api.session()).resolves.toEqual({ session: null, required: true });
    await expect(api.startSession("123456", "M1")).resolves.toEqual(session);
    const [url, init] = fetchFn.mock.calls[1];
    expect(url).toBe(sessionPath);
    expect(init?.credentials).toBe("same-origin");
    expect(JSON.stringify(init?.headers)).toContain("X-RhemAlice-Terminal");
    expect(JSON.parse(String(init?.body))).toEqual({ pin: "123456", table_code: "M1" });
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
      expect(markup).toContain("Chamar garçom");
      expect(markup).toContain("Minha conta");
      expect(markup).not.toContain("Sem conexão");
    }
  });
  it("shell warns when the connection drops", () => {
    const markup = render(<TabletShell identity={identity} path="/tablet/menu" online={false} theme="light"
      onToggleTheme={() => {}} onNavigate={() => {}}><p /></TabletShell>);
    expect(markup).toContain("Sem conexão com o servidor");
  });
  it("start page asks the waiter for the individual PIN and the table code (9.7)", () => {
    const markup = render(<StartPage online start={{ pending: false, error: "invalid_credentials", submit: () => {} }} />);
    expect(markup).toContain("Iniciar atendimento");
    expect(markup).toContain("Seu PIN");
    expect(markup).toContain("Código da mesa");
    expect(markup).toContain("PIN ou código da mesa incorreto");
  });
  it("shows the server production state with text, never an invented percentage", () => {
    const markup = render(<ConsumptionView attendance={{ id: "a1", number: 4, status: "open",
      opened_at: "2026-12-04T12:00:00Z", subtotal_cents: 3500, service_fee_cents: 0, discount_cents: 0,
      total_cents: 3500, paid_cents: 0, balance_cents: 3500, production_status: "partially_delivered",
      items: [{ id: "i1", parent_item_id: null, kind: "product", description: "Burger", quantity: 2,
        unit_price_cents: 1750, total_cents: 3500, note: null, status: "sent", origin: "tablet",
        created_at: "2026-12-04T12:01:00Z", production_status: "partially_delivered", delivered_quantity: 1 }] }}
      onMenu={() => {}} />);
    expect(markup).toContain("Acompanhe seu pedido");
    expect(markup).toContain("Parte do pedido já foi entregue.");
    expect(markup).toContain("Parcialmente entregue (1/2)");
  });
  it("production summary renders ready and delivered states distinctly", () => {
    expect(render(<ProductionSummary status="ready" />)).toContain("Seu pedido está pronto.");
    const delivered = render(<ProductionSummary status="delivered" />);
    expect(delivered).toContain("Pedido entregue");
    expect(delivered).not.toContain("Parte do pedido");
  });
  it("shell without a started table says so instead of inventing a mesa", () => {
    const markup = render(<TabletShell identity={{ ...identity, table: null }} table={null} path="/tablet/menu"
      online theme="light" onToggleTheme={() => {}} onNavigate={() => {}}><p /></TabletShell>);
    expect(markup).toContain("Sem mesa");
  });
});
