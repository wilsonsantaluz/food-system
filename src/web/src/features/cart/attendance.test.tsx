import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import {
  BillView, ConsumptionView, ServicePanel, WelcomeBanner, groupConsumption, requestStatusText,
} from "../../apps/tablet/AttendancePages";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { attendancePath, createCartApi, orderBlocker, pollDelay, serviceRequestsPath, submissionMessage } from "./api";
import type { Attendance, ServiceRequest } from "./api";
import { ApiError } from "../../shared/api/client";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const render = (node: ReactNode, mode: "light" | "dark" = "light") =>
  renderToStaticMarkup(<ThemeProvider theme={createAppTheme(mode)}>{node}</ThemeProvider>);

const item = (id: string, description: string, extra: Partial<Attendance["items"][number]> = {}) => ({
  id, parent_item_id: null, kind: "product", description, quantity: 1, unit_price_cents: 3000, total_cents: 3000,
  note: null, status: "sent" as const, origin: "tablet" as const, created_at: "2026-12-01T12:00:00Z", ...extra,
});
const attendance: Attendance = {
  id: "11111111-1111-4111-8111-111111111111", number: 7, status: "open", opened_at: "2026-12-01T12:00:00Z",
  subtotal_cents: 4400, service_fee_cents: 440, discount_cents: 0, total_cents: 4840, paid_cents: 0, balance_cents: 4840,
  items: [
    item("a", "Burger", { note: "sem cebola" }),
    item("a1", "Bacon", { parent_item_id: "a", kind: "addon", total_cents: 500, unit_price_cents: 500 }),
    item("b", "Suco", { status: "pending", origin: "staff", total_cents: 900, unit_price_cents: 900 }),
  ],
};
const request = (kind: ServiceRequest["kind"], status: ServiceRequest["status"] = "pending"): ServiceRequest => ({
  id: "22222222-2222-4222-8222-22222222222" + kind.length, kind, status, attendance_id: attendance.id,
  created_at: "2026-12-01T12:00:00Z", acknowledged_at: status === "acknowledged" ? "2026-12-01T12:01:00Z" : null,
});

describe("table state client", () => {
  it("reads consumption, totals and open calls with the terminal cookie", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(200, { attendance, requests: [request("waiter")] }));
    const state = await createCartApi(fetchFn).tableState();
    expect(fetchFn.mock.calls[0][0]).toBe(attendancePath);
    expect(state.attendance?.total_cents).toBe(4840);
    expect(state.requests.map(r => r.kind)).toEqual(["waiter"]);
    await expect(createCartApi(async () => json(200, { attendance: null })).tableState())
      .resolves.toEqual({ attendance: null, requests: [], self_open: false, tab_code_required: false });
    // Autoatendimento: sem comanda, a mesa pode pedir (o primeiro envio abre a mesa).
    await expect(createCartApi(async () => json(200, { attendance: null, self_open: true })).tableState())
      .resolves.toEqual({ attendance: null, requests: [], self_open: true, tab_code_required: false });
    expect(orderBlocker(null, true)).toBe("");
    expect(orderBlocker(null)).toMatch(/não foi aberta/);
  });
  it("sends calls with the attendance being viewed and the CSRF header", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(201, request("bill")));
    await createCartApi(fetchFn).callService("bill", attendance.id);
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(serviceRequestsPath);
    expect(JSON.parse(String(init?.body))).toEqual({ kind: "bill", attendance_id: attendance.id });
    expect(JSON.stringify(init?.headers)).toContain("X-RhemAlice-Terminal");
    await expect(createCartApi(async () => json(200, request("waiter"))).callService("waiter", null)).resolves
      .toMatchObject({ kind: "waiter" });
    await expect(createCartApi(async () => json(409, { error: "attendance_required" })).callService("bill", null))
      .rejects.toMatchObject({ status: 409, code: "attendance_required" });
    await expect(createCartApi(fetchFn).cancelService("../x")).rejects.toThrow(RangeError);
  });
  it("backs off the polling on failures up to two minutes", () => {
    expect([0, 1, 2, 3, 4, 10].map(pollDelay)).toEqual([15_000, 30_000, 60_000, 120_000, 120_000, 120_000]);
  });
  it("explains call refusals", () => {
    expect(submissionMessage(new ApiError(409, "attendance_required"))).toMatch(/mesa aberta/);
    expect(submissionMessage(new ApiError(409, "service_request_not_pending"))).toMatch(/a caminho/);
  });
});

describe("consumption and bill screens", () => {
  it("groups add-ons under their item and shows kitchen status and origin", () => {
    expect(groupConsumption(attendance.items).map(l => [l.description, l.children.map(c => c.description)]))
      .toEqual([["Burger", ["Bacon"]], ["Suco", []]]);
    for (const mode of ["light", "dark"] as const) {
      const markup = render(<ConsumptionView attendance={attendance} onMenu={() => {}} />, mode);
      expect(markup).toContain("Meus pedidos");
      expect(markup).toMatch(/R\$\s35,00/);          // burger + bacon
      expect(markup).toContain("Na cozinha");
      expect(markup).toContain("Lançado pelo atendente");
      expect(markup).toContain("Obs.: sem cebola");
    }
    expect(render(<ConsumptionView attendance={null} onMenu={() => {}} />)).toContain("A mesa ainda não foi aberta");
  });
  it("shows the official totals, discount, payments and the bill request", () => {
    const closing = { ...attendance, status: "closing" as const, discount_cents: 100, total_cents: 4740,
      paid_cents: 2000, balance_cents: 2740 };
    const markup = render(<BillView attendance={closing} requests={[request("bill", "acknowledged")]} busy={false}
      onBill={() => {}} onMenu={() => {}} />, "dark");
    expect(markup).toMatch(/Desconto.*−\sR\$\s1,00/);
    expect(markup).toMatch(/Total.*R\$\s47,40/);
    expect(markup).toMatch(/Já pago.*R\$\s20,00/);
    expect(markup).toMatch(/Falta pagar.*R\$\s27,40/);
    expect(markup).toContain("sendo fechada pelo atendente");
    expect(markup).toContain("Conta pedida");
    expect(markup).toContain("já viu");
    const open = render(<BillView attendance={attendance} requests={[]} busy={false} onBill={() => {}} onMenu={() => {}} />);
    expect(open).toContain("Pedir a conta");
    expect(open).not.toContain("Desconto");
  });
  it("offers calls, blocks repeated or impossible ones and lets the consumer cancel a pending call", () => {
    const markup = render(<ServicePanel requests={[request("waiter")]} hasAttendance={false} busy={false} message=""
      onCall={() => {}} onCancel={() => {}} />);
    expect(markup).toContain("Chamar garçom (já chamado)");
    expect(markup).toContain("Pedir a conta (mesa não aberta)");
    expect(markup).toContain("Cancelar");
    expect(requestStatusText(request("help", "acknowledged"))).toMatch(/a caminho/);
    expect(render(<WelcomeBanner table="07" onCall={() => {}} />)).toContain("Bem-vindo à mesa 07!");
  });
});
