import { ThemeProvider } from "@mui/material/styles";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import { CartView, SentView, optionsText } from "../../apps/tablet/CartPage";
import { ProductCustomizer } from "../../apps/tablet/ProductDialog";
import { createAppTheme } from "../../shared/theme/muiTheme";
import type { TabletMenuItem, TabletOptionGroup } from "../menu/api";
import { createCartApi, orderBlocker, sendCart, submissionMessage, submissionsPath } from "./api";
import type { Submission } from "./api";
import {
  averageCents, buildLine, cartCount, cartReducer, cartTotal, checkGroup, emptyCart, newKey, priceLine,
  selectionsValid, stepOption, submissionContent, submissionItems, submissionKey, toggleOption,
} from "./cart";
import type { CartState, Selection } from "./cart";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const burger: TabletMenuItem = {
  product_id: "00000000-0000-4000-8000-000000000001", code: "BURGER", description: "Hambúrguer", category: "Lanches",
  unit: "UN", available: true, amount_cents: 3000, image_url: null,
};

const point: TabletOptionGroup = {
  id: "g-point", question: "Ponto", pricing: "additional", min_answers: 1, max_answers: 1, min_quantity: 1,
  max_quantity: 1, options: [
    { id: "rare", description: "Mal passado", additional_cents: 0, included: true },
    { id: "medium", description: "Ao ponto", additional_cents: 0, included: true }],
};
const extras: TabletOptionGroup = {
  id: "g-extras", question: "Adicionais", pricing: "additional", min_answers: 0, max_answers: 2, min_quantity: 0,
  max_quantity: 3, options: [
    { id: "bacon", description: "Bacon", additional_cents: 500, included: false },
    { id: "cheese", description: "Queijo", additional_cents: 300, included: false },
    { id: "egg", description: "Ovo", additional_cents: 250, included: false }],
};
const flavors: TabletOptionGroup = {
  id: "g-flavors", question: "Sabores", pricing: "average", min_answers: 1, max_answers: 2, min_quantity: 1,
  max_quantity: 2, options: [
    { id: "calabresa", description: "Calabresa", additional_cents: 0, included: true, amount_cents: 4000 },
    { id: "marguerita", description: "Marguerita", additional_cents: 0, included: true, amount_cents: 5001 },
    { id: "atum", description: "Atum", additional_cents: 0, included: true, amount_cents: null }],
};
const sel = (...ids: string[]): Selection[] => ids.map(optionId => ({ optionId, quantity: 1 }));
const line = (selections: Selection[], quantity = 1, note = "", id = newKey()) =>
  buildLine({ item: burger, groups: [point, extras], selections, quantity, note }, id);
const attendance = "11111111-1111-4111-8111-111111111111";

describe("cart pricing and option rules (mirror of the server rules)", () => {
  it("charges extras per unit and multiplies by quantity", () => {
    expect(priceLine(3000, [point, extras], sel("medium", "bacon", "cheese"), 2))
      .toEqual({ unitCents: 3000, addonsCents: 800, totalCents: 7600, priced: true });
    expect(priceLine(3000, [point, extras], [{ optionId: "medium", quantity: 1 }, { optionId: "bacon", quantity: 2 }], 1)
      .totalCents).toBe(4000);
  });
  it("averages flavors like TOptionRules.Average (round half up at the end)", () => {
    expect(averageCents([4000, 5001], [1, 1])).toBe(4501);
    expect(averageCents([1000, 2000], [2, 1])).toBe(1333);
    expect(averageCents([1, 2], [1, 1])).toBe(2);
    expect(priceLine(0, [flavors], sel("calabresa", "marguerita"), 1).totalCents).toBe(4501);
    expect(priceLine(0, [flavors], sel("atum"), 1).priced).toBe(false);
  });
  it("validates required groups and answer/quantity limits", () => {
    expect(checkGroup(point, []).ok).toBe(false);
    expect(checkGroup(point, []).message).toBe("Escolha uma opção");
    expect(selectionsValid([point, extras], sel("medium"))).toBe(true);
    expect(selectionsValid([point, extras], sel("bacon"))).toBe(false);
    expect(selectionsValid([point, extras], sel("medium", "bacon", "cheese", "egg"))).toBe(false);
    expect(selectionsValid([point, extras], sel("medium", "unknown"))).toBe(false);
    expect(selectionsValid([point, extras], [...sel("medium"), ...sel("medium")])).toBe(false);
    // Quantidade mínima também obriga a responder (min_answers 0 + min_quantity 1).
    const ice = { ...extras, min_quantity: 1, max_answers: 1, max_quantity: 1 };
    expect(selectionsValid([ice], [])).toBe(false);
  });
  it("toggles single and multiple choices within the limits", () => {
    expect(toggleOption(point, sel("rare"), "medium")).toEqual(sel("medium"));
    expect(toggleOption(point, sel("medium"), "medium")).toEqual([]);
    const two = sel("bacon", "cheese");
    expect(toggleOption(extras, two, "egg")).toBe(two);  // terceiro adicional recusado
    const repeat = { ...extras, max_answers: 1, max_quantity: 3 };
    expect(stepOption(repeat, sel("bacon"), "bacon", 1)).toEqual([{ optionId: "bacon", quantity: 2 }]);
    expect(stepOption(repeat, sel("bacon"), "bacon", -1)).toEqual([]);
  });
});

describe("cart state", () => {
  it("keeps the same product with different customizations as different lines", () => {
    const a = line(sel("medium", "bacon"));
    const b = line(sel("rare"));
    const c = line(sel("bacon", "medium"));  // mesma personalização em outra ordem
    let state = cartReducer(emptyCart, { type: "add", line: a, attendanceId: attendance });
    state = cartReducer(state, { type: "add", line: b, attendanceId: attendance });
    state = cartReducer(state, { type: "add", line: c, attendanceId: attendance });
    expect(state.lines.map(l => l.quantity)).toEqual([2, 1]);
    expect(cartCount(state.lines)).toBe(3);
    expect(cartTotal(state.lines)).toBe(2 * 3500 + 3000);
    expect(line(sel("medium"), 1, "sem cebola").signature).not.toBe(line(sel("medium")).signature);
  });
  it("edits, changes quantity and removes unsent lines", () => {
    const a = line(sel("medium"));
    let state = cartReducer(emptyCart, { type: "add", line: a, attendanceId: attendance });
    state = cartReducer(state, { type: "quantity", lineId: a.lineId, quantity: 150 });
    expect(state.lines[0]).toMatchObject({ quantity: 99, totalCents: 99 * 3000 });
    state = cartReducer(state, { type: "replace", lineId: a.lineId, line: line(sel("rare", "egg"), 2) });
    expect(state.lines[0]).toMatchObject({ lineId: a.lineId, quantity: 2, totalCents: 6500 });
    state = cartReducer(state, { type: "remove", lineId: a.lineId });
    expect(state.lines).toEqual([]);
  });
  it("never carries the cart to another attendance", () => {
    let state = cartReducer(emptyCart, { type: "add", line: line(sel("medium")), attendanceId: attendance });
    expect(cartReducer(state, { type: "attendance", attendanceId: attendance })).toBe(state);
    expect(cartReducer(state, { type: "attendance", attendanceId: null }).lines).toEqual([]);
    state = cartReducer(state, { type: "add", line: line(sel("rare")), attendanceId: "22222222-2222-4222-8222-222222222222" });
    expect(state.lines).toHaveLength(1);
  });
  it("applies the server prices after a price change", () => {
    const state = cartReducer(emptyCart, { type: "add", line: line(sel("medium", "bacon"), 2), attendanceId: attendance });
    const changed = cartReducer({ ...state, pending: { key: "k", content: "c" } },
      { type: "prices", changes: [{ index: 0, expected_total_cents: 7000, total_cents: 7400, unit_price_cents: 3200 }] });
    expect(changed.lines[0]).toMatchObject({ totalCents: 7400, unitCents: 3200, addonsCents: 500 });
    expect(changed.pending).toBeNull();
  });
});

describe("submission body and idempotency key", () => {
  const state: CartState = { attendanceId: attendance, pending: null,
    lines: [line(sel("medium", "bacon"), 1, "sem cebola"), line(sel("rare"), 2)] };
  it("sends only product, quantity, note, choices and the total the consumer saw", () => {
    const items = submissionItems(state.lines);
    expect(items[0]).toEqual({ product_id: burger.product_id, quantity: 1, note: "sem cebola",
      options: [{ option_id: "medium", quantity: 1 }, { option_id: "bacon", quantity: 1 }], expected_total_cents: 3500 });
    expect(JSON.stringify(items)).not.toMatch(/unit_price|table|establishment|order_id/);
  });
  it("reuses the key while the content is the same (double tap, timeout) and renews it otherwise", () => {
    const first = submissionKey(state, attendance, () => "key-0000000000000001");
    const same = submissionKey({ ...state, pending: first }, attendance, () => "key-0000000000000002");
    expect(same).toBe(first);
    const edited = { ...state, pending: first, lines: [state.lines[0]] };
    expect(submissionKey(edited, attendance, () => "key-0000000000000003").key).toBe("key-0000000000000003");
    expect(first.content).toBe(submissionContent(attendance, state.lines));
  });
  it("creates random v4 keys without crypto.randomUUID (plain HTTP on the LAN)", () => {
    expect(newKey()).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
    expect(newKey(bytes => bytes.fill(255))).toBe("ffffffff-ffff-4fff-bfff-ffffffffffff");
    expect(newKey()).not.toBe(newKey());
  });
});

const submission: Submission = {
  id: "s1", idempotency_key: "key-0000000000000001", attendance_id: attendance, order_number: 12, total_cents: 3500,
  created_at: "2026-12-01T12:00:00Z", replayed: false, items: [
    { id: "i1", parent_item_id: null, kind: "product", description: "Hambúrguer", quantity: 1, unit_price_cents: 3000,
      total_cents: 3000, note: null, status: "sent" }],
};
const body = { idempotency_key: "key-0000000000000001", attendance_id: attendance, items: [] };

describe("submission client", () => {
  it("posts with the terminal cookie and CSRF header, never a token", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => json(201, submission));
    await expect(createCartApi(fetchFn).submit(body)).resolves.toEqual(submission);
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(submissionsPath);
    expect(init?.method).toBe("POST");
    expect(init?.credentials).toBe("same-origin");
    expect(JSON.stringify(init?.headers)).toContain("X-RhemAlice-Terminal");
    expect(JSON.stringify(init?.headers)).not.toMatch(/authorization/i);
  });
  it("only reports success after the server confirms (POST 2xx or the key found after a lost response)", async () => {
    const replay = vi.fn(async (_url: string, init?: RequestInit) =>
      init?.method === "POST" ? json(200, { ...submission, replayed: true }) : json(404, {}));
    expect((await sendCart(createCartApi(replay), body)).kind).toBe("sent");

    const lost = vi.fn(async (_url: string, init?: RequestInit) => {
      if (init?.method === "POST") throw new TypeError("network");
      return json(200, submission);
    });
    const recovered = await sendCart(createCartApi(lost), body);
    expect(recovered).toEqual({ kind: "sent", submission });
    expect(lost.mock.calls[1][0]).toBe(`${submissionsPath}/${body.idempotency_key}`);

    const notReceived = vi.fn(async (_url: string, init?: RequestInit) =>
      init?.method === "POST" ? json(503, { error: "database_busy" }) : json(404, { error: "not_found" }));
    expect((await sendCart(createCartApi(notReceived), body)).kind).toBe("uncertain");

    const offline = vi.fn(async () => { throw new TypeError("network"); });
    expect((await sendCart(createCartApi(offline), body)).kind).toBe("uncertain");
  });
  it("reads price changes and rejected lines without treating them as success", async () => {
    const changes = [{ index: 0, expected_total_cents: 900, total_cents: 950, unit_price_cents: 950 }];
    expect(await sendCart(createCartApi(async () => json(409, { error: "price_changed", items: changes })), body))
      .toEqual({ kind: "price_changed", changes });
    const rejected = await sendCart(createCartApi(async () => json(422, { error: "product_not_in_menu", item_index: 1 })), body);
    expect(rejected.kind).toBe("rejected");
    expect(rejected.kind === "rejected" && "itemIndex" in rejected.error && rejected.error.itemIndex).toBe(1);
    const closed = await sendCart(createCartApi(async () => json(409, { error: "attendance_closed" })), body);
    expect(closed.kind === "rejected" && submissionMessage(closed.error)).toMatch(/em fechamento/);
  });
  it("explains why the table cannot order", () => {
    expect(orderBlocker(undefined)).toMatch(/Verificando/);
    expect(orderBlocker(null)).toMatch(/ainda não foi aberta/);
    expect(orderBlocker({ id: attendance, number: 1, status: "closing", opened_at: "" })).toMatch(/fechamento/);
    expect(orderBlocker({ id: attendance, number: 1, status: "open", opened_at: "" })).toBe("");
  });
});

describe("cart screens", () => {
  const render = (node: ReactNode, mode: "light" | "dark" = "light") =>
    renderToStaticMarkup(<ThemeProvider theme={createAppTheme(mode)}>{node}</ThemeProvider>);
  const lines = [line(sel("medium", "bacon"), 1, "sem cebola"), line(sel("rare"), 2)];
  const view = (overrides: Partial<Parameters<typeof CartView>[0]> = {}) => <CartView lines={lines} blocked=""
    phase={{ kind: "idle" }} notice="" onClearNotice={() => {}} onMenu={() => {}} onQuantity={() => {}}
    onRemove={() => {}} onEdit={() => {}} onReview={() => {}} onRetry={() => {}} {...overrides} />;

  it("lists lines with choices, notes and the total in both themes", () => {
    for (const mode of ["light", "dark"] as const) {
      const markup = render(view(), mode);
      expect(markup).toContain("Seu pedido");
      expect(markup).toMatch(/Ao ponto · Bacon \(\+ R\$\s5,00\)/);
      expect(markup).toContain("Obs.: sem cebola");
      expect(markup).toMatch(/R\$\s95,00/);
      expect(markup).toContain("Revisar e enviar");
    }
    expect(optionsText(line([{ optionId: "medium", quantity: 1 }, { optionId: "bacon", quantity: 2 }])))
      .toMatch(/^Ao ponto · 2× Bacon/);
  });
  it("shows empty, blocked, failure and unavailable states", () => {
    expect(render(view({ lines: [] }))).toContain("Seu pedido está vazio");
    expect(render(view({ blocked: orderBlocker(null) }))).toContain("ainda não foi aberta");
    const failed = render(view({ phase: { kind: "failed", message: "Não conseguimos confirmar o envio.", uncertain: true } }));
    expect(failed).toContain("Tentar novamente");
    const menu = { at: "", currency: "BRL" as const, categories: [], items: [{ ...burger, available: false, amount_cents: null }] };
    expect(render(view({ menu }))).toContain("Indisponível");
  });
  it("confirms the sent order with the order number", () => {
    const markup = render(<SentView submission={submission} onMenu={() => {}} />, "dark");
    expect(markup).toContain("Pedido enviado!");
    expect(markup).toContain("comanda 12");
  });
  it("renders choices as touch targets with the pending rule", () => {
    const markup = render(<ProductCustomizer groups={[point, extras, flavors]} selections={sel("bacon")}
      onSelections={() => {}} quantity={2} onQuantity={() => {}} note="" onNote={() => {}} />);
    expect(markup).toContain('role="radio"');
    expect(markup).toContain('role="checkbox"');
    expect(markup).toContain("Escolha uma opção");
    expect(markup).toMatch(/\+ R\$\s5,00/);
    expect(markup).toContain("indisponível");  // sabor sem preço vigente
    expect(markup).toContain("Observação (opcional)");
  });
});
