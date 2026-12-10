import { describe, expect, it } from "vitest";
import { recentTabCodes, rememberTabCode } from "./recentCodes";

describe("comandas usadas no tablet", () => {
  it("lembra sem repetir e zera quando o atendimento termina", () => {
    rememberTabCode("REST-001", 1);
    rememberTabCode("REST-002", 1);
    rememberTabCode("rest-001", 1);
    expect(recentTabCodes(1)).toEqual(["rest-001", "REST-002"]);
    expect(recentTabCodes(2)).toEqual([]);
    rememberTabCode("REST-009", 2);
    expect(recentTabCodes(2)).toEqual(["REST-009"]);
    expect(recentTabCodes(1)).toEqual([]);
  });
});
