import { describe, expect, it, vi } from "vitest";

import { ApiError } from "../../shared/api/client";
import { createAdminApi, newIdempotencyKey } from "../../shared/api/admin";

const companyId = "11111111-1111-4111-8111-111111111111";
const establishmentId = "22222222-2222-4222-8222-222222222222";
const itemId = "33333333-3333-4333-8333-333333333333";
const warehouseId = "44444444-4444-4444-8444-444444444444";
const unitId = "55555555-5555-4555-8555-555555555555";
const key = "0f1e2d3c4b5a69788796a5b4c3d2e1f0";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const noContent = () => new Response(null, { status: 204 });

function recording(response: Response) {
  // Uma nova Response por chamada: o mock pode ser reutilizado sem consumir o corpo.
  const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => response.clone());
  return { fetchFn, api: createAdminApi(fetchFn) };
}

// base()/requireId() lançam de forma síncrona; converte em rejeição para usar .rejects.
const rejection = (run: () => unknown) => Promise.resolve().then(run);

const headersOf = (init?: RequestInit) => init?.headers as Record<string, string>;

describe("admin list/read URLs and query string", () => {
  it("builds company URLs with page, size, search, active, sort and filters", async () => {
    const page = { data: [], meta: { page: 2, page_size: 50, total: 0 } };
    const { fetchFn, api } = recording(json(200, page));
    const apiWithBase = createAdminApi(fetchFn, "https://api.local");

    const result = await apiWithBase.list("tok", "company", companyId, "customers", {
      page: 2, pageSize: 50, search: " Ana ", active: true, sort: "name",
      filters: { status: "ok", ignored: undefined, blank: "" },
    });

    expect(fetchFn).toHaveBeenCalledTimes(1);
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(
      `https://api.local/v1/companies/${companyId}/customers` +
      "?page=2&page_size=50&q=Ana&active=true&sort=name&status=ok");
    expect(init?.method).toBe("GET");
    expect(init?.body).toBeUndefined();
    expect(headersOf(init)).toEqual({ Accept: "application/json", Authorization: "Bearer tok" });
    expect(init?.credentials).toBe("omit");
    expect(init?.cache).toBe("no-store");
    expect(init?.redirect).toBe("error");
    expect(result).toEqual(page);
    expect(api).toBeDefined();
  });

  it("builds establishment URLs and emits active=false, omitting active=all", async () => {
    const { fetchFn, api } = recording(json(200, { data: [], meta: { page: 1, page_size: 10, total: 0 } }));
    await api.list("tok", "establishment", establishmentId, "products", { active: false });
    await api.list("tok", "establishment", establishmentId, "products", { active: "all" });

    expect(fetchFn.mock.calls.map(call => call[0])).toEqual([
      `/v1/establishments/${establishmentId}/products?active=false`,
      `/v1/establishments/${establishmentId}/products`,
    ]);
  });

  it("reads a single resource by id", async () => {
    const { fetchFn, api } = recording(json(200, { id: itemId }));
    await api.read("tok", "company", companyId, "customers", itemId);
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/customers/${itemId}`);
    expect(init?.method).toBe("GET");
  });

  it("lookup requests the first 200 active rows and returns the data array", async () => {
    const data = [{ id: itemId, name: "Balcão" }];
    const { fetchFn, api } = recording(json(200, { data, meta: { page: 1, page_size: 200, total: 1 } }));
    const rows = await api.lookup("tok", "establishment", establishmentId, "warehouses");
    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/warehouses?page_size=200&active=true`);
    expect(rows).toEqual(data);
  });
});

describe("admin create/update/remove", () => {
  it("creates with POST, bearer token, JSON body and accepts 201", async () => {
    const created = { id: itemId, name: "Ana", version: 1 };
    const { fetchFn, api } = recording(json(201, created));

    const result = await api.create("tok", "company", companyId, "customers", { name: "Ana" });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/customers`);
    expect(init?.method).toBe("POST");
    expect(headersOf(init)).toEqual({
      Accept: "application/json",
      Authorization: "Bearer tok",
      "Content-Type": "application/json",
    });
    expect(JSON.parse(String(init?.body))).toEqual({ name: "Ana" });
    expect(result).toEqual(created);
  });

  it("updates with PUT and sends If-Match with the row version", async () => {
    const updated = { id: itemId, name: "Bia", version: 4 };
    const { fetchFn, api } = recording(json(200, updated));

    const result = await api.update("tok", "establishment", establishmentId, "products",
      itemId, { name: "Bia" }, 3);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/products/${itemId}`);
    expect(init?.method).toBe("PUT");
    expect(headersOf(init)["If-Match"]).toBe('"3"');
    expect(headersOf(init).Authorization).toBe("Bearer tok");
    expect(JSON.parse(String(init?.body))).toEqual({ name: "Bia" });
    expect(result).toEqual(updated);
  });

  it("removes with DELETE, sends If-Match and expects 204", async () => {
    const { fetchFn, api } = recording(noContent());

    await expect(api.remove("tok", "company", companyId, "customers", itemId, 4))
      .resolves.toBeUndefined();

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/customers/${itemId}`);
    expect(init?.method).toBe("DELETE");
    expect(headersOf(init)["If-Match"]).toBe('"4"');
    expect(headersOf(init)["Content-Type"]).toBeUndefined();
    expect(init?.body).toBeUndefined();
  });

  it("rejects non-UUID owners and ids before calling the API", async () => {
    const { fetchFn, api } = recording(json(200, {}));

    await expect(rejection(() => api.list("tok", "company", "not-a-uuid", "customers")))
      .rejects.toMatchObject({ status: 400, code: "invalid_company" });
    await expect(rejection(() => api.list("tok", "establishment", "../escape", "products")))
      .rejects.toMatchObject({ status: 400, code: "invalid_establishment" });
    await expect(rejection(() => api.read("tok", "company", companyId, "customers", "../../users")))
      .rejects.toMatchObject({ status: 400, code: "invalid_identificador" });
    await expect(rejection(() => api.update("tok", "company", companyId, "customers", "bad", {}, 1)))
      .rejects.toBeInstanceOf(ApiError);

    expect(fetchFn).not.toHaveBeenCalled();
  });
});

describe("admin stock commands", () => {
  it("receives with the documented snake_case payload and path", async () => {
    const receipt = { id: itemId, lines: [] };
    const { fetchFn, api } = recording(json(201, receipt));
    const lines = [{ product_id: itemId, unit_id: unitId, quantity_milli: 1500, unit_cost_cents: 250 }];

    const result = await api.receive("tok", establishmentId, {
      warehouseId, supplierName: "Fornecedor", document: "NF 1", idempotencyKey: key, lines,
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/receipts`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      warehouse_id: warehouseId,
      supplier_name: "Fornecedor",
      document: "NF 1",
      idempotency_key: key,
      lines,
    });
    expect(result).toEqual(receipt);
  });

  it("defaults optional receipt supplier/document to empty strings", async () => {
    const { fetchFn, api } = recording(json(201, { id: itemId }));
    await api.receive("tok", establishmentId, {
      warehouseId, idempotencyKey: key, lines: [],
    });
    expect(JSON.parse(String(fetchFn.mock.calls[0][1]?.body))).toMatchObject({
      supplier_name: "", document: "",
    });
  });

  it("issues with the exact payload", async () => {
    const movement = { id: itemId, kind: "issue" };
    const { fetchFn, api } = recording(json(201, movement));

    const result = await api.issue("tok", establishmentId, {
      warehouseId, productId: itemId, reason: "Consumo interno",
      idempotencyKey: key, quantityMilli: 750, unitCostCents: 120,
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/issues`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      warehouse_id: warehouseId,
      product_id: itemId,
      reason: "Consumo interno",
      idempotency_key: key,
      quantity_milli: 750,
      unit_cost_cents: 120,
    });
    expect(result).toEqual(movement);
  });

  it("transfers with the exact payload", async () => {
    const toWarehouseId = "66666666-6666-4666-8666-666666666666";
    const transfer = { id: itemId, from_warehouse_id: warehouseId, to_warehouse_id: toWarehouseId };
    const { fetchFn, api } = recording(json(201, transfer));
    const lines = [{ product_id: itemId, quantity_milli: 2500 }];

    const result = await api.transfer("tok", establishmentId, {
      fromWarehouseId: warehouseId, toWarehouseId: toWarehouseId,
      reason: "Reposição", idempotencyKey: key, lines,
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/transfers`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      from_warehouse_id: warehouseId,
      to_warehouse_id: toWarehouseId,
      reason: "Reposição",
      idempotency_key: key,
      lines,
    });
    expect(result).toEqual(transfer);
  });

  it("reverses a movement through its nested path", async () => {
    const reversal = { id: itemId, kind: "reversal" };
    const { fetchFn, api } = recording(json(201, reversal));

    const result = await api.reverse("tok", establishmentId, itemId, {
      reason: "Erro de lançamento", idempotencyKey: key,
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(
      `/v1/establishments/${establishmentId}/stock/movements/${itemId}/reverse`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      reason: "Erro de lançamento", idempotency_key: key,
    });
    expect(result).toEqual(reversal);
  });

  it("validates establishment, movement and warehouse identifiers", async () => {
    const { fetchFn, api } = recording(json(200, { data: [] }));

    await expect(rejection(() => api.receive("tok", "bad", {
      warehouseId, idempotencyKey: key, lines: [],
    }))).rejects.toMatchObject({ status: 400, code: "invalid_establishment" });
    await expect(rejection(() => api.reverse("tok", establishmentId, "../../users", {
      reason: "x", idempotencyKey: key,
    }))).rejects.toMatchObject({ status: 400, code: "invalid_identificador" });
    await expect(rejection(() => api.balances("tok", establishmentId, { warehouseId: "bad" })))
      .rejects.toMatchObject({ status: 400, code: "invalid_identificador" });

    expect(fetchFn).not.toHaveBeenCalled();
  });

  it("builds balance and movement filters as snake_case query params", async () => {
    const { fetchFn, api } = recording(json(200, { data: [] }));

    await api.balances("tok", establishmentId, {
      warehouseId, search: " arroz ", belowMinimum: true, limit: 20,
    });
    await api.movements("tok", establishmentId, {
      productId: itemId, warehouseId, kind: "issue", limit: 5,
    });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/stock/balances` +
      `?warehouse_id=${warehouseId}&search=arroz&below_minimum=true&limit=20`);
    expect(fetchFn.mock.calls[1][0]).toBe(
      `/v1/establishments/${establishmentId}/stock/movements` +
      `?product_id=${itemId}&warehouse_id=${warehouseId}&kind=issue&limit=5`);
  });
});

describe("admin stock indicators", () => {
  const indicators = {
    products_tracked: 12, below_minimum: 3, out_of_stock: 1,
    total_value_cents: 12345, reconciliation_mismatches: 0,
  };

  it("reads the establishment indicators object", async () => {
    const { fetchFn, api } = recording(json(200, indicators));

    const result = await api.indicators("tok", establishmentId);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/indicators`);
    expect(init?.method).toBe("GET");
    expect(headersOf(init).Authorization).toBe("Bearer tok");
    expect(result).toEqual(indicators);
  });

  it("emits warehouse_id as a snake_case query only when informed", async () => {
    const { fetchFn, api } = recording(json(200, indicators));

    await api.indicators("tok", establishmentId, { warehouseId });
    await api.indicators("tok", establishmentId, { warehouseId: "" });

    expect(fetchFn.mock.calls.map(call => call[0])).toEqual([
      `/v1/establishments/${establishmentId}/stock/indicators?warehouse_id=${warehouseId}`,
      `/v1/establishments/${establishmentId}/stock/indicators`,
    ]);
  });

  it("validates the establishment and warehouse identifiers", async () => {
    const { fetchFn, api } = recording(json(200, indicators));

    await expect(rejection(() => api.indicators("tok", "bad")))
      .rejects.toMatchObject({ status: 400, code: "invalid_establishment" });
    await expect(rejection(() => api.indicators("tok", establishmentId, { warehouseId: "bad" })))
      .rejects.toMatchObject({ status: 400, code: "invalid_identificador" });

    expect(fetchFn).not.toHaveBeenCalled();
  });
});

describe("admin stock counts and production", () => {
  it("lists counts with the optional limit query", async () => {
    const data = [{ id: itemId, warehouse_id: warehouseId, lines: [] }];
    const { fetchFn, api } = recording(json(200, { data }));

    const result = await api.counts("tok", establishmentId, { limit: 25 });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(
      `/v1/establishments/${establishmentId}/stock/counts?limit=25`);
    expect(init?.method).toBe("GET");
    expect(result).toEqual(data);
  });

  it("creates a count with the documented snake_case payload", async () => {
    const count = { id: itemId, lines: [] };
    const { fetchFn, api } = recording(json(201, count));
    const lines = [
      { product_id: itemId, counted_milli: 0 },
      { product_id: warehouseId, counted_milli: 2500 },
    ];

    const result = await api.createCount("tok", establishmentId, {
      warehouseId, notes: "Contagem mensal", idempotencyKey: key, lines,
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/counts`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      warehouse_id: warehouseId,
      notes: "Contagem mensal",
      idempotency_key: key,
      lines,
    });
    expect(result).toEqual(count);
  });

  it("defaults optional count notes to an empty string", async () => {
    const { fetchFn, api } = recording(json(201, { id: itemId }));
    await api.createCount("tok", establishmentId, {
      warehouseId, idempotencyKey: key, lines: [],
    });
    expect(JSON.parse(String(fetchFn.mock.calls[0][1]?.body))).toMatchObject({ notes: "" });
  });

  it("produces with the exact payload", async () => {
    const production = { id: itemId, lines: [] };
    const { fetchFn, api } = recording(json(201, production));

    const result = await api.produce("tok", establishmentId, {
      warehouseId, productId: itemId, quantityMilli: 1500,
      idempotencyKey: key, notes: "Lote 1",
    });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/stock/production`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      warehouse_id: warehouseId,
      product_id: itemId,
      quantity_milli: 1500,
      idempotency_key: key,
      notes: "Lote 1",
    });
    expect(result).toEqual(production);
  });

  it("lists productions with the optional limit query", async () => {
    const data = [{ id: itemId, warehouse_id: warehouseId, lines: [] }];
    const { fetchFn, api } = recording(json(200, { data }));

    const result = await api.productions("tok", establishmentId, { limit: 10 });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/stock/productions?limit=10`);
    expect(result).toEqual(data);
  });

  it("requests a recipe explosion with the quantity in milli", async () => {
    const data = [{ product_id: itemId, quantity_milli: 500 }];
    const { fetchFn, api } = recording(json(200, { data }));

    const result = await api.recipeExplosion("tok", establishmentId, itemId, 1500);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(
      `/v1/establishments/${establishmentId}/stock/recipes/${itemId}/explosion` +
      "?quantity_milli=1500");
    expect(init?.method).toBe("GET");
    expect(result).toEqual(data);
  });

  it("rejects non-UUID warehouse/recipe ids and invalid quantities", async () => {
    const { fetchFn, api } = recording(json(200, { data: [] }));

    await expect(rejection(() => api.createCount("tok", establishmentId, {
      warehouseId: "bad", idempotencyKey: key, lines: [],
    }))).rejects.toMatchObject({ status: 400, code: "invalid_identificador" });
    await expect(rejection(() => api.recipeExplosion("tok", establishmentId, "bad", 1000)))
      .rejects.toMatchObject({ status: 400, code: "invalid_identificador" });
    await expect(rejection(() => api.recipeExplosion("tok", establishmentId, itemId, -1)))
      .rejects.toMatchObject({ status: 400, code: "invalid_quantity" });
    await expect(rejection(() => api.produce("tok", establishmentId, {
      warehouseId, productId: "bad", quantityMilli: 1000, idempotencyKey: key,
    }))).rejects.toMatchObject({ status: 400, code: "invalid_identificador" });

    expect(fetchFn).not.toHaveBeenCalled();
  });
});

describe("admin terminals and tablet settings", () => {
  it("requests a pairing code with POST .../pairing-code and expects 201", async () => {
    const pairing = { code: "ABC", code_display: "ABC-DEF", expires_at: "x", expires_in: 600, terminal: {} };
    const { fetchFn, api } = recording(json(201, pairing));

    const result = await api.pairingCode("tok", establishmentId, itemId);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(
      `/v1/establishments/${establishmentId}/table-terminals/${itemId}/pairing-code`);
    expect(init?.method).toBe("POST");
    expect(init?.body).toBeUndefined();
    expect(headersOf(init).Authorization).toBe("Bearer tok");
    expect(result).toEqual(pairing);
  });

  it("revokes the terminal credential with POST .../revoke", async () => {
    const { fetchFn, api } = recording(json(200, { id: itemId }));
    await api.revokeTerminal("tok", establishmentId, itemId);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/table-terminals/${itemId}/revoke`);
    expect(init?.method).toBe("POST");
    expect(init?.body).toBeUndefined();
  });

  it("reads and saves tablet settings with GET/PUT", async () => {
    const { fetchFn, api } = recording(json(200, { self_open: true }));

    await expect(api.readTabletSettings("tok", establishmentId))
      .resolves.toEqual({ self_open: true });
    await api.saveTabletSettings("tok", establishmentId, false);

    expect(fetchFn.mock.calls[0][0]).toBe(`/v1/establishments/${establishmentId}/tablet-settings`);
    expect(fetchFn.mock.calls[0][1]?.method).toBe("GET");
    expect(fetchFn.mock.calls[1][0]).toBe(`/v1/establishments/${establishmentId}/tablet-settings`);
    expect(fetchFn.mock.calls[1][1]?.method).toBe("PUT");
    expect(JSON.parse(String(fetchFn.mock.calls[1][1]?.body))).toEqual({ self_open: false });
    expect(headersOf(fetchFn.mock.calls[1][1])["Content-Type"]).toBe("application/json");
  });
});

describe("admin error handling and idempotency key", () => {
  it("maps unexpected statuses to ApiError with the server error code", async () => {
    const conflict = createAdminApi(async () => json(409, { error: "version_conflict" }));
    await expect(conflict.remove("tok", "company", companyId, "customers", itemId, 1))
      .rejects.toMatchObject({ status: 409, code: "version_conflict" });
  });

  it("maps network failures to an offline ApiError", async () => {
    const offline = createAdminApi(async () => { throw new TypeError("network"); });
    await expect(offline.list("tok", "company", companyId, "customers"))
      .rejects.toMatchObject({ status: 0, code: "offline" });
  });

  it("generates 32 lowercase hex characters, unique per call", () => {
    const first = newIdempotencyKey();
    const second = newIdempotencyKey();
    expect(first).toMatch(/^[0-9a-f]{32}$/);
    expect(second).toMatch(/^[0-9a-f]{32}$/);
    expect(first).not.toBe(second);
  });
});
