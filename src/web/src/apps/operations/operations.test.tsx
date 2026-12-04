import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { ConnectionStatus } from "./components/ConnectionBanner";
import { MoneyText } from "./components/MoneyText";
import { StateView } from "./components/StateView";
import { StatusBadge } from "./components/StatusBadge";
import { canAccess, firstAllowedPath, moduleForPath, operationalModules, visibleModules } from "./moduleAccess";

const render = (node: ReactNode, mode: "light" | "dark" = "light") =>
  renderToStaticMarkup(<ThemeProvider theme={createAppTheme(mode)}>{node}</ThemeProvider>);

const all = ["orders.read", "orders.write", "orders.close", "payments.write", "cash.operate", "menus.read",
  "catalog.read", "payment_methods.read", "production.read", "floor.read"];

describe("operational module access", () => {
  it("shows only modules whose full permission set is present", () => {
    expect(visibleModules(all).map(module => module.id)).toEqual(["pdv", "pedidos", "cozinha"]);
    expect(visibleModules(["orders.read"]).map(module => module.id)).toEqual([]);
    expect(visibleModules(["orders.read", "floor.read"]).map(module => module.id)).toEqual(["pedidos"]);
    expect(visibleModules([])).toEqual([]);
    expect(canAccess(operationalModules[0], all)).toBe(true);
    expect(canAccess(operationalModules[0], ["orders.read"])).toBe(false);
  });
  it("maps paths and falls back only to an allowed module", () => {
    expect(moduleForPath("/pedidos/123")?.id).toBe("pedidos");
    expect(moduleForPath("/painel")).toBeUndefined();
    expect(firstAllowedPath(all)).toBe("/pdv");
    expect(firstAllowedPath(["orders.read", "floor.read"])).toBe("/pedidos");
    expect(firstAllowedPath([])).toBe("/pdv");
  });
});

describe("operational components", () => {
  it("always renders status with text and icon", () => {
    for (const state of ["waiting", "preparing", "ready", "delivered", "cancelled", "closing"] as const) {
      const html = render(<StatusBadge state={state} />);
      expect(html).toContain("MuiChip-label");
      expect(html).toMatch(/Aguardando|Em preparação|Pronto|Entregue|Cancelado|Em fechamento/);
      expect(html).toContain("MuiSvgIcon-root");
    }
  });
  it("shows explicit loading, error and offline states", () => {
    expect(render(<StateView state="loading" />)).toContain('role="status"');
    expect(render(<StateView state="loading" />)).toContain("Carregando");
    expect(render(<StateView state="error" />)).toContain('role="alert"');
    expect(render(<StateView state="offline" />)).toContain("Sem conexão");
  });
  it("formats integer cents and labels the connection", () => {
    expect(render(<MoneyText cents={1234} />)).toMatch(/R\$\s?12,34/);
    expect(render(<MoneyText cents={null} />)).toContain("—");
    expect(render(<ConnectionStatus online />)).toContain("Conectado");
    expect(render(<ConnectionStatus online={false} />)).toContain("Sem conexão");
  });
});
