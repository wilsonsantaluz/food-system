import { ThemeProvider } from "@mui/material/styles";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { menuChannelForOrderChannel, pdvCatalogChannel } from "../../../features/catalog/channel";
import { createAppTheme } from "../../../shared/theme/muiTheme";
import { centsInput, inputCents } from "./money";
import { ActiveOrdersPanel } from "./ActiveOrdersPanel";
import { OrderPanel } from "./OrderPanel";
import type { Order } from "../../../features/orders/api";

const order: Order = {
  id: "11111111-1111-1111-1111-111111111111", number: 14, business_date: "2026-12-04", channel: "counter",
  table_id: null, table_identification: null, status: "open", people: null, customer_document: null,
  opened_at: "2026-12-04T12:00:00Z", closed_at: null, paid_at: null, subtotal_cents: 7990,
  service_fee_bps: 0, service_fee_cents: 0, discount_cents: 0, discount_reason: null, total_cents: 7990,
  paid_cents: 0, change_cents: 0, balance_cents: 7990, cancel_reason: null, version: 2, customer_id: null,
  customer_name: null, customer_phone: null, delivery_address: null, delivery_zone_id: null,
  delivery_zone_description: null, delivery_fee_cents: 0, estimated_minutes: null, scheduled_for: null,
  courier_id: null, attendant_id: null, note: null, stage: null, call_number: "14", finish_on_payment: false,
  commercial_pending_count: 0,
  items: [{ id: "22222222-2222-2222-2222-222222222222", line: 1, product_id: "33333333-3333-3333-3333-333333333333",
    parent_item_id: null, kind: "product", option_id: null, code: "P1", description: "Picanha", unit_code: "UN",
    quantity: 1, paid_quantity: 0, unit_price_cents: 7990, total_cents: 7990, note: null, status: "pending",
    service_fee_exempt: false, sent_at: null, cancel_reason: null, created_at: "2026-12-04T12:00:00Z",
    origin: "staff" }],
  payments: [], fiscal: null,
};

describe("PDV money and channel policy", () => {
  it("parses Brazilian and decimal amounts into integer cents", () => {
    expect(inputCents("12,34")).toBe(1234);
    expect(inputCents("1.234,56")).toBe(123456);
    expect(inputCents("12.34")).toBe(1234);
    expect(inputCents("0")).toBe(0);
    expect(inputCents("")).toBeNull();
    expect(inputCents("1,234")).toBeNull();
    expect(centsInput(1234)).toBe("12,34");
  });
  it("keeps the menu channel outside the components", () => {
    expect(pdvCatalogChannel()).toEqual({ orderChannel: "counter", menuChannel: "salon" });
    expect(menuChannelForOrderChannel("delivery")).toBe("delivery");
    expect(menuChannelForOrderChannel("pickup")).toBe("salon");
  });
  it("renders the order totals and the action bar", () => {
    const html = renderToStaticMarkup(<ThemeProvider theme={createAppTheme("light")}>
      <OrderPanel order={order} busy={false} canTrack onAddProducts={() => {}} onRefresh={() => {}}
        onSend={() => {}} onRemove={() => {}} onQuantity={() => {}} onPay={() => {}} onSplit={() => {}} onTracking={() => {}} />
    </ThemeProvider>);
    expect(html).toContain("Comanda 14");
    expect(html).toContain("Picanha");
    expect(html).toMatch(/R\$\s?79,90/);
    expect(html).toContain("Receber");
    expect(html).toContain("Enviar produção");
    expect(html).toContain("Adicionar produtos");
    expect(html).not.toContain("Nova venda");
  });
  it("shows active orders as the PDV starting workspace", () => {
    const html = renderToStaticMarkup(<ThemeProvider theme={createAppTheme("light")}>
      <ActiveOrdersPanel orders={[order]} selectedId={null} busy={false} loading={false} onSelect={() => {}} />
    </ThemeProvider>);
    expect(html).toContain("Comandas em andamento");
    expect(html).toContain("Comanda 14");
    expect(html).toContain("Balcão");
    expect(html).toMatch(/R\$\s?79,90/);
  });
  it("does not repeat sale actions in the empty order panel", () => {
    const html = renderToStaticMarkup(<ThemeProvider theme={createAppTheme("light")}>
      <OrderPanel order={null} busy={false} canTrack={false} onAddProducts={() => {}} onRefresh={() => {}}
        onSend={() => {}} onRemove={() => {}} onQuantity={() => {}} onPay={() => {}} onSplit={() => {}}
        onTracking={() => {}} />
    </ThemeProvider>);
    expect(html).toContain("Nenhuma comanda selecionada");
    expect(html).not.toContain("Nova venda");
  });
});
