import { ThemeProvider } from "@mui/material/styles";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { createAppTheme } from "../../../shared/theme/muiTheme";
import type { ProductionItem } from "../../../features/production/api";
import { KdsCard } from "./KdsPage";

const item: ProductionItem = {
  id: "11111111-1111-1111-1111-111111111111", order_id: "22222222-2222-2222-2222-222222222222",
  order_item_id: "33333333-3333-3333-3333-333333333333", order_number: 14, channel: "salon",
  table_identification: "08", call_number: null, order_status: "open", paid: false,
  product_id: "44444444-4444-4444-4444-444444444444", description: "Picanha", note: "sem alho",
  origin: "staff", quantity: 2, delivered_quantity: 0, delivery_status: "pending", status: "waiting",
  sector_id: "55555555-5555-5555-5555-555555555555", sector_name: "Cozinha", sector_missing: false,
  direct_delivery: false, attention_minutes: 15, critical_minutes: 25, cancel_request_status: "none",
  cancel_requested_by: null, cancel_requested_at: null, cancel_reason: null, cancel_authorized_by: null,
  cancel_authorized_at: null, cancel_denied_by: null, cancel_denied_at: null, cancel_denied_reason: null,
  commercial_resolution: "none", commercial_resolved_by: null, commercial_resolved_at: null,
  commercial_resolution_reason: null,
  opened_at: "2026-12-04T12:00:00Z", sent_at: "2026-12-04T12:00:00Z", started_at: null, ready_at: null,
  delivered_at: null, cancelled_at: null, updated_at: "2026-12-04T12:00:00Z", version: 1,
  children: [{ description: "Salada", kind: "included", note: null, quantity: 2 }],
};

const render = (now: number) => renderToStaticMarkup(<ThemeProvider theme={createAppTheme("light")}>
  <KdsCard item={item} now={now} mode="interactive" can={() => false} busy={false}
    onStart={() => {}} onReady={() => {}} onDeliver={() => {}} onPartial={() => {}} onRequestCancel={() => {}}
    onAuthorize={() => {}} onDeny={() => {}} onHistory={() => {}} />
</ThemeProvider>);

describe("KDS card", () => {
  it("shows order, table, quantity, complement and note without financial values", () => {
    const html = render(Date.parse(item.sent_at!) + 60_000);
    expect(html).toContain("#14");
    expect(html).toContain("Mesa 08");
    expect(html).toContain("2 × Picanha");
    expect(html).toContain("Salada");
    expect(html).toContain("sem alho");
    expect(html).not.toMatch(/R\$/);
  });
  it("shows attention and critical time with text, not only color", () => {
    const attention = render(Date.parse(item.sent_at!) + 16 * 60_000);
    expect(attention).toContain("Atenção ao tempo");
    const critical = render(Date.parse(item.sent_at!) + 26 * 60_000);
    expect(critical).toContain("Atrasado");
    expect(critical).toContain("prioridade");
  });
});
