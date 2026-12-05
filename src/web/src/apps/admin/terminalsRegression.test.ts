import { describe, expect, it, vi } from "vitest";

import { createAdminApi } from "../../shared/api/admin";
import { terminalPayload } from "./terminalPayload";

const establishmentId = "22222222-2222-4222-8222-222222222222";
const terminalId = "77777777-7777-4777-8777-777777777777";

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

function recording(response: Response) {
  const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) => response.clone());
  return { fetchFn, api: createAdminApi(fetchFn) };
}

/**
 * Regressão: o terminal é um aparelho com identidade própria e não exige mesa. O cadastro
 * deve ser possível sem vínculo com mesa; a mesa do atendimento vem da sessão do garçom.
 */
describe("terminal sem mesa (regressão)", () => {
  it("monta o corpo apenas com nome e situação, sem table_id", () => {
    const payload = terminalPayload("  Tablet do salão  ", true);
    expect(payload).toEqual({ name: "Tablet do salão", active: true });
    expect(payload).not.toHaveProperty("table_id");
    expect(payload).not.toHaveProperty("tableId");
  });

  it("cria terminal sem mesa e aceita 201 do servidor", async () => {
    const created = { id: terminalId, name: "Tablet do salão", active: true,
      table_id: null, version: 1 };
    const { fetchFn, api } = recording(json(201, created));

    const result = await api.create("tok", "establishment", establishmentId,
      "table-terminals", terminalPayload("Tablet do salão", true));

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/table-terminals`);
    expect(init?.method).toBe("POST");
    const body = JSON.parse(String(init?.body));
    expect(body).toEqual({ name: "Tablet do salão", active: true });
    expect(body).not.toHaveProperty("table_id");
    expect(result).toEqual(created);
  });

  it("edita terminal sem mesa enviando If-Match e sem table_id", async () => {
    const updated = { id: terminalId, name: "Tablet da varanda", active: false,
      table_id: null, version: 4 };
    const { fetchFn, api } = recording(json(200, updated));

    const result = await api.update("tok", "establishment", establishmentId,
      "table-terminals", terminalId, terminalPayload("Tablet da varanda", false), 3);

    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${establishmentId}/table-terminals/${terminalId}`);
    expect(init?.method).toBe("PUT");
    expect((init?.headers as Record<string, string>)["If-Match"]).toBe('"3"');
    const body = JSON.parse(String(init?.body));
    expect(body).toEqual({ name: "Tablet da varanda", active: false });
    expect(body).not.toHaveProperty("table_id");
    expect(result).toEqual(updated);
  });
});
