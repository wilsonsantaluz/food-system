import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { Laboratory } from "./Laboratory";
import { ConfirmDialog, DataTable } from "./components";

describe("initial application screen", () => {
  it("explains that operational functionality is not available yet", () => {
    const markup = renderToStaticMarkup(<Laboratory />);

    expect(markup).toContain("<h1>RhemAlice-Food</h1>");
    expect(markup).toContain("Nenhum dado operacional foi cadastrado.");
    expect(markup).toContain("Protótipo com dados fictícios");
    expect(markup).toContain("Tema claro");
  });
  it("explains empty filtered results", () => {
    const markup = renderToStaticMarkup(<DataTable<string> caption="Exemplos" rows={[]}
      rowKey={row => row} columns={[{ key: "name", label: "Nome", render: row => row }]} />);
    expect(markup).toContain("Nenhum exemplo encontrado");
    expect(markup).toContain("Ajuste o filtro");
  });
  it("labels the confirmation preview as non-operational", () => {
    const markup = renderToStaticMarkup(<ConfirmDialog onClose={() => {}} />);
    expect(markup).toContain("aria-labelledby=");
    expect(markup).toContain("Nenhuma operação comercial será executada.");
  });
});
