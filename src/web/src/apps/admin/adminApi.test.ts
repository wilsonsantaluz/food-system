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

function recording(...responses: Response[]) {
  // Uma nova Response por chamada: o mock pode ser reutilizado sem consumir o corpo.
  // Várias respostas permitem simular paginação (a última é reaproveitada).
  let index = 0;
  const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
    responses[Math.min(index++, responses.length - 1)].clone());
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

  it("lookup requests active rows in blocks of 100 (server limit) and returns all pages", async () => {
    const first = [{ id: itemId, name: "Balcão" }];
    const second = [{ id: "outro", name: "Depósito" }];
    const { fetchFn, api } = recording(
      json(200, { data: first, meta: { page: 1, page_size: 100, total: 2 } }),
      json(200, { data: second, meta: { page: 2, page_size: 100, total: 2 } }));
    const rows = await api.lookup("tok", "establishment", establishmentId, "warehouses");
    expect(fetchFn.mock.calls.map(call => call[0])).toEqual([
      `/v1/establishments/${establishmentId}/warehouses?page=1&page_size=100&active=true`,
      `/v1/establishments/${establishmentId}/warehouses?page=2&page_size=100&active=true`,
    ]);
    expect(rows).toEqual([...first, ...second]);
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

describe("admin configuration settings", () => {
  const fiscalInput = {
    legalName: "Rhema Alimentos", tradeName: "", stateRegistration: "123", municipalRegistration: "",
    taxRegime: 3, zipCode: "01000-000", street: "Rua A", streetNumber: "10", complement: "",
    district: "Centro", city: "São Paulo", cityCode: "3550308", state: "sp", phone: "",
    environment: "homologation" as const, nfceEnabled: true, nfceSeries: 1, nfceNextNumber: 42,
    cscId: "000001",
  };

  it("reads fiscal settings with GET and saves a full replacement with If-Match", async () => {
    const { fetchFn, api } = recording(json(200, { legal_name: "Rhema Alimentos", version: 8 }));

    await expect(api.readFiscalSettings("tok", establishmentId))
      .resolves.toEqual({ legal_name: "Rhema Alimentos", version: 8 });
    await api.saveFiscalSettings("tok", establishmentId, fiscalInput, 8);

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/fiscal-settings`);
    expect(fetchFn.mock.calls[0][1]?.method).toBe("GET");
    const [url, init] = fetchFn.mock.calls[1];
    expect(url).toBe(`/v1/establishments/${establishmentId}/fiscal-settings`);
    expect(init?.method).toBe("PUT");
    expect(headersOf(init)["If-Match"]).toBe('"8"');
    const body = JSON.parse(String(init?.body));
    expect(body).toMatchObject({
      legal_name: "Rhema Alimentos", tax_regime: 3, state: "SP", environment: "homologation",
      nfce_enabled: true, nfce_series: 1, nfce_next_number: 42, csc_id: "000001",
    });
    expect(body).not.toHaveProperty("csc_token");
  });

  it("sends csc_token null only when the operator clears the secret", async () => {
    const { fetchFn, api } = recording(json(200, {}));
    await api.saveFiscalSettings("tok", establishmentId,
      { ...fiscalInput, cscToken: null }, 2);
    const body = JSON.parse(String(fetchFn.mock.calls[0][1]?.body));
    expect(body.csc_token).toBeNull();
    expect(headersOf(fetchFn.mock.calls[0][1])["If-Match"]).toBe('"2"');
  });

  it("reads SMTP, omits an empty password and keeps the new one when typed", async () => {
    const { fetchFn, api } = recording(json(200, { enabled: true, has_password: true }));
    const smtp = {
      enabled: true, host: "smtp.local", port: 587, security: "starttls",
      username: "mailer", fromName: "Rhema", fromEmail: "no-reply@rhema.local",
      notifyEmail: "avisos@rhema.local",
    };

    await api.readSmtpSettings("tok", establishmentId);
    await api.saveSmtpSettings("tok", establishmentId, smtp);
    await api.saveSmtpSettings("tok", establishmentId, { ...smtp, password: "segredo" });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/notifications/smtp`);
    expect(fetchFn.mock.calls[1][0]).toBe(
      `/v1/establishments/${establishmentId}/notifications/smtp`);
    const withoutPassword = JSON.parse(String(fetchFn.mock.calls[1][1]?.body));
    expect(withoutPassword).toEqual({
      enabled: true, host: "smtp.local", port: 587, security: "starttls",
      username: "mailer", from_name: "Rhema", from_email: "no-reply@rhema.local",
      notify_email: "avisos@rhema.local",
    });
    expect(withoutPassword).not.toHaveProperty("password");
    expect(JSON.parse(String(fetchFn.mock.calls[2][1]?.body)).password).toBe("segredo");
  });

  it("accepts 422 from the SMTP test and returns the server message", async () => {
    const { fetchFn, api } = recording(json(422, { ok: false, message: "Conexão recusada." }));
    await expect(api.testSmtpSettings("tok", establishmentId, " teste@rhema.local "))
      .resolves.toEqual({ ok: false, message: "Conexão recusada." });
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/notifications/smtp/test`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({ to_email: "teste@rhema.local" });
  });

  it("reads backup state and saves scheduling with the installation directory", async () => {
    const { fetchFn, api } = recording(json(200, { settings: { directory: "C:\\backups" } }));
    await api.readBackupState("tok", establishmentId);
    await api.saveBackupSettings("tok", establishmentId, {
      enabled: true, directory: "C:\\backups", frequency: "weekly", time: "03:30",
      weekday: 5, retention: 20, notifyOnFailure: true,
    });

    expect(fetchFn.mock.calls[0][0]).toBe(`/v1/establishments/${establishmentId}/backup`);
    const [url, init] = fetchFn.mock.calls[1];
    expect(url).toBe(`/v1/establishments/${establishmentId}/backup/settings`);
    expect(init?.method).toBe("PUT");
    expect(JSON.parse(String(init?.body))).toEqual({
      enabled: true, directory: "C:\\backups", frequency: "weekly", time: "03:30",
      weekday: 5, retention: 20, notify_on_failure: true,
    });
  });

  it("reads and saves the public panel with all fields and If-Match", async () => {
    const { fetchFn, api } = recording(json(200, { version: 4 }));
    await api.readPublicPanelSettings("tok", establishmentId);
    await api.savePublicPanelSettings("tok", establishmentId, {
      displayName: " Salão ", mode: "tracking", theme: "light",
      showCounter: true, showPickup: false, showDelivery: true,
      refreshSeconds: 5, highlightSeconds: 8, remainSeconds: 40, credentialDays: 60,
      trackingAfterHours: 12, trackingAbsoluteHours: 36, audioEnabled: true,
      institutionalMessage: "Bem-vindo!",
    }, 4);

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/public-panel/settings`);
    const [url, init] = fetchFn.mock.calls[1];
    expect(url).toBe(`/v1/establishments/${establishmentId}/public-panel/settings`);
    expect(headersOf(init)["If-Match"]).toBe('"4"');
    expect(JSON.parse(String(init?.body))).toEqual({
      display_name: "Salão", mode: "tracking", theme: "light",
      show_counter: true, show_pickup: false, show_delivery: true,
      refresh_seconds: 5, highlight_seconds: 8, remain_seconds: 40, credential_days: 60,
      tracking_after_hours: 12, tracking_absolute_hours: 36, audio_enabled: true,
      institutional_message: "Bem-vindo!",
    });
  });

  it("sends If-Match \"0\" when the panel was never changed", async () => {
    const { fetchFn, api } = recording(json(200, { version: 1 }));
    await api.savePublicPanelSettings("tok", establishmentId, {
      displayName: "", mode: "pickup", theme: "dark", showCounter: true, showPickup: true,
      showDelivery: true, refreshSeconds: 4, highlightSeconds: 6, remainSeconds: 30,
      credentialDays: 90, trackingAfterHours: 24, trackingAbsoluteHours: 48,
      audioEnabled: false, institutionalMessage: "",
    }, 0);
    expect(headersOf(fetchFn.mock.calls[0][1])["If-Match"]).toBe('"0"');
  });
});

describe("admin product images", () => {
  const imageId = "66666666-6666-4666-8666-666666666666";

  it("lists images under the product and returns the data array", async () => {
    const data = [{ id: imageId, media_type: "image/png" }];
    const { fetchFn, api } = recording(json(200, { data, meta: { page: 1, page_size: 10, total: 1 } }));

    const rows = await api.productImages("tok", companyId, itemId);

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/companies/${companyId}/products/${itemId}/images`);
    expect(fetchFn.mock.calls[0][1]?.method).toBe("GET");
    expect(rows).toEqual(data);
  });

  it("uploads JSON base64 with POST and expects 201", async () => {
    const created = { id: imageId, media_type: "image/jpeg" };
    const { fetchFn, api } = recording(json(201, created));

    const result = await api.addProductImage("tok", companyId, itemId,
      { mediaType: "image/jpeg", dataBase64: "QUJD" });

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/products/${itemId}/images`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({
      media_type: "image/jpeg", data_base64: "QUJD",
    });
    expect(result).toEqual(created);
  });

  it("fetches authenticated image content as a blob", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
      new Response(new Blob(["pixels"], { type: "image/png" }), { status: 200 }));
    const api = createAdminApi(fetchFn);

    const blob = await api.productImageContent("tok", companyId, imageId);

    expect(await blob.text()).toBe("pixels");
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/product-images/${imageId}/content`);
    expect(init?.method).toBe("GET");
    expect(headersOf(init).Authorization).toBe("Bearer tok");
  });

  it("removes an image with DELETE and expects 204", async () => {
    const { fetchFn, api } = recording(noContent());
    await expect(api.removeProductImage("tok", companyId, imageId)).resolves.toBeUndefined();
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/companies/${companyId}/product-images/${imageId}`);
    expect(init?.method).toBe("DELETE");
  });

  it("rejects invalid product and image ids before calling the server", async () => {
    const { fetchFn, api } = recording(json(200, { data: [], meta: { page: 1, page_size: 1, total: 0 } }));
    await expect(rejection(() => api.productImages("tok", companyId, "not-a-uuid")))
      .rejects.toMatchObject({ code: "invalid_identificador" });
    await expect(rejection(() => api.removeProductImage("tok", companyId, "bad")))
      .rejects.toMatchObject({ code: "invalid_identificador" });
    expect(fetchFn).not.toHaveBeenCalled();
  });
});

describe("admin gestão reports, cash and fiscal", () => {
  it("reads the sales report with from/to as query params only when informed", async () => {
    const report = { from: "2026-12-01", to: "2026-12-04", orders_count: 0,
      items_count: 0, gross_cents: 0, paid_cents: 0, open_cents: 0,
      average_ticket_cents: 0, by_channel: [], by_payment: [], top_products: [] };
    const { fetchFn, api } = recording(json(200, report));

    await api.salesReport("tok", establishmentId);
    await api.salesReport("tok", establishmentId, { from: "2026-12-01", to: "2026-12-04" });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/reports/sales`);
    expect(fetchFn.mock.calls[1][0]).toBe(
      `/v1/establishments/${establishmentId}/reports/sales?from=2026-12-01&to=2026-12-04`);
    expect(headersOf(fetchFn.mock.calls[1][1]).Authorization).toBe("Bearer tok");
  });

  it("lists cash sessions by date and returns the data array", async () => {
    const data = [{ id: itemId, status: "open" }];
    const { fetchFn, api } = recording(json(200, { data, meta: { page: 1, page_size: 1, total: 1 } }));

    const rows = await api.cashSessions("tok", establishmentId, { date: "2026-12-04" });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/cash-sessions?date=2026-12-04`);
    expect(rows).toEqual(data);
  });

  it("reads a cash session and rejects a non-UUID id before calling the API", async () => {
    const { fetchFn, api } = recording(json(200, { id: itemId, movements: [], totals: [] }));
    await api.cashSession("tok", establishmentId, itemId);
    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/cash-sessions/${itemId}`);
    await expect(rejection(() => api.cashSession("tok", establishmentId, "bad")))
      .rejects.toMatchObject({ code: "invalid_identificador" });
    expect(fetchFn).toHaveBeenCalledTimes(1);
  });

  it("lists fiscal documents with status/limit and returns the data array", async () => {
    const data = [{ id: itemId, status: "authorized", number: 7 }];
    const { fetchFn, api } = recording(json(200, { data, meta: { page: 1, page_size: 50, total: 1 } }));

    const rows = await api.fiscalDocuments("tok", establishmentId, { status: "authorized", limit: 50 });

    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/fiscal/documents?status=authorized&limit=50`);
    expect(fetchFn.mock.calls[0][1]?.method).toBe("GET");
    expect(rows).toEqual(data);
  });

  it("reads a fiscal document by id", async () => {
    const { fetchFn, api } = recording(json(200, { id: itemId, status: "authorized" }));
    await api.fiscalDocument("tok", establishmentId, itemId);
    expect(fetchFn.mock.calls[0][0]).toBe(
      `/v1/establishments/${establishmentId}/fiscal/documents/${itemId}`);
  });

  it("downloads the fiscal XML as an authenticated blob", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
      new Response(new Blob(["<nfeProc/>"], { type: "application/xml" }), { status: 200 }));
    const api = createAdminApi(fetchFn);

    const blob = await api.fiscalDocumentXml("tok", establishmentId, itemId);

    expect(await blob.text()).toBe("<nfeProc/>");
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/fiscal/documents/${itemId}/xml`);
    expect(headersOf(init).Authorization).toBe("Bearer tok");
    expect(headersOf(init).Accept).toBe("application/xml");
  });

  it("cancels a fiscal document with a trimmed justification and expects 200", async () => {
    const result = { id: itemId, status: "cancelled",
      event: { status_code: 135, status_reason: "Evento registrado", protocol: "123" } };
    const { fetchFn, api } = recording(json(200, result));

    const event = await api.cancelFiscalDocument("tok", establishmentId, itemId,
      "  Erro de emissão na venda  ");

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/fiscal/documents/${itemId}/cancel`);
    expect(init?.method).toBe("POST");
    expect(JSON.parse(String(init?.body))).toEqual({ reason: "Erro de emissão na venda" });
    expect(event).toEqual(result);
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
