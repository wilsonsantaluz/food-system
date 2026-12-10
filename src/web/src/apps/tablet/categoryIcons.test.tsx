import { describe, expect, it } from "vitest";
import { categoryIcon } from "./categoryIcons";

describe("ícone da categoria sem cadastro", () => {
  it("escolhe pelo nome, sem acento nem maiúsculas, e cai no talher", () => {
    expect(categoryIcon("Pizzas").key).toBe("pizza");
    expect(categoryIcon("Bebidas").key).toBe("bar");
    expect(categoryIcon("Sobremesas").key).toBe("cake");
    expect(categoryIcon("Guarnições").key).toBe("grass");
    expect(categoryIcon("Para compartilhar").key).toBe("tapas");
    expect(categoryIcon("Lanches").key).toBe("lunch");
    expect(categoryIcon("Pratos principais").key).toBeNull();
    expect(categoryIcon(null).key).toBeNull();
  });
});
