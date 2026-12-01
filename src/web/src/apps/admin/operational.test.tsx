import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";

import { ApiError, apiBaseUrl, createApi, formatCents, groupTablesByRoom } from "../../shared/api/client";
import type { DiningTable, MenuItem, Room } from "../../shared/api/client";
import { FloorGrid, LoginForm, MenuList, OperationalApp } from "./operational";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
let counter = 100;
const item = (description: string, category: string, cents: number | null): MenuItem => ({
  menu_id: id(1), menu_name: "Salão", product_id: id(counter++), code: description.slice(0, 4),
  description, category, unit: "UN", position: 0, amount_cents: cents, image_id: null,
});
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

describe("api client", () => {
  it("sends the in-memory bearer token and decodes JSON", async () => {
    const fetchFn = vi.fn(async (_url: string, _init?: RequestInit) =>
      json(200, { items: [], channel: "salon", at: "x", currency: "BRL" }));
    await createApi(fetchFn).menuView("tok", id(7), "salon");
    const [url, init] = fetchFn.mock.calls[0];
    expect(url).toBe(`/v1/establishments/${id(7)}/menu-view?channel=salon`);
    expect((init?.headers as Record<string, string>).Authorization).toBe("Bearer tok");
    expect(init?.credentials).toBe("omit");
  });
  it("maps API and network failures to typed errors", async () => {
    const denied = createApi(async () => json(403, { error: "permission_denied" }));
    await expect(denied.rooms("t", id(1))).rejects.toMatchObject({ status: 403, code: "permission_denied" });
    const offline = createApi(async () => { throw new TypeError("network"); });
    await expect(offline.contexts("t")).rejects.toBeInstanceOf(ApiError);
    await expect(offline.contexts("t")).rejects.toMatchObject({ status: 0 });
  });
  it("rejects tampered identifiers before calling the API", async () => {
    const fetchFn = vi.fn();
    await expect(createApi(fetchFn).tables("t", "../../users")).rejects.toMatchObject({ code: "invalid_identifier" });
    expect(fetchFn).not.toHaveBeenCalled();
  });
});

describe("operational rendering", () => {
  it("formats integer cents without fallback prices", () => {
    expect(formatCents(1250).replace(/\s/g, " ")).toBe("R$ 12,50");
    expect(formatCents(null)).toBe("Sem preço vigente");
    expect(() => formatCents(12.5)).toThrow(RangeError);
  });
  it("groups the menu by category and shows unpriced items explicitly", () => {
    const markup = renderToStaticMarkup(<MenuList items={[item("Suco", "Bebidas", 900), item("Prato", "Pratos", null)]} />);
    expect(markup).toContain("<h3>Bebidas</h3>");
    expect(markup).toContain("Sem preço vigente");
    expect(renderToStaticMarkup(<MenuList items={[]} />)).toContain("Cardápio vazio");
  });
  it("renders only active rooms and tables ordered by position, without occupancy", () => {
    const rooms: Room[] = [{ id: id(1), name: "Varanda", position: 2, active: true },
      { id: id(2), name: "Salão", position: 1, active: true }, { id: id(3), name: "Antigo", position: 0, active: false }];
    const tables: DiningTable[] = [
      { id: id(4), room_id: id(2), identification: "M02", capacity: 4, position: 2, active: true },
      { id: id(5), room_id: id(2), identification: "M01", capacity: null, position: 1, active: true },
      { id: id(6), room_id: id(2), identification: "M99", capacity: 2, position: 0, active: false }];
    expect(groupTablesByRoom(rooms, tables).map(group => group.room.name)).toEqual(["Salão", "Varanda"]);
    const markup = renderToStaticMarkup(<FloorGrid rooms={rooms} tables={tables} />);
    expect(markup.indexOf("M01")).toBeLessThan(markup.indexOf("M02"));
    expect(markup).not.toContain("M99");
    expect(markup).not.toMatch(/ocupad|livre/i);
  });
  it("starts signed out with an accessible login form", () => {
    const markup = renderToStaticMarkup(<OperationalApp api={createApi(vi.fn())} />);
    expect(markup).toContain('type="password"');
    expect(markup).toContain('autoComplete="current-password"');
    const error = renderToStaticMarkup(<LoginForm busy={false} error="Usuário ou senha inválidos." onSubmit={() => {}} />);
    expect(error).toContain('role="alert"');
  });
});

describe("apiBaseUrl", () => {
  it("usa a mesma origem quando não configurada", () => {
    expect(apiBaseUrl(undefined)).toBe("");
    expect(apiBaseUrl("  ")).toBe("");
  });
  it("normaliza a URL configurada e rejeita esquemas não HTTP", () => {
    expect(apiBaseUrl("https://servidor.local:8443/")).toBe("https://servidor.local:8443");
    expect(apiBaseUrl("http://192.168.0.10:8090")).toBe("http://192.168.0.10:8090");
    expect(() => apiBaseUrl("ftp://servidor")).toThrow();
  });
  it("prefixa as chamadas com a URL base", async () => {
    const calls: string[] = [];
    const api = createApi(async (url) => { calls.push(String(url)); return new Response(null, { status: 204 }); },
      apiBaseUrl("http://192.168.0.10:8090/"));
    await api.signOut("tok");
    expect(calls).toEqual(["http://192.168.0.10:8090/v1/sessions/current"]);
  });
});
