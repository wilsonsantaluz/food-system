import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { PermissionGuard, StatusBadge } from "../../shared/components/admin/primitives";

// @testing-library/react não é dependência do projeto; usamos o mesmo renderToStaticMarkup
// já adotado em operational.test.tsx (react-dom é dependência existente).
describe("PermissionGuard", () => {
  it("hides children when a required permission is missing", () => {
    const markup = renderToStaticMarkup(
      <PermissionGuard permissions={["stock.read"]} required="stock.write">
        <span>segredo</span>
      </PermissionGuard>);
    expect(markup).not.toContain("segredo");
  });

  it("shows children when all required permissions are present", () => {
    const markup = renderToStaticMarkup(
      <PermissionGuard permissions={["stock.read", "stock.write"]}
        required={["stock.read", "stock.write"]}>
        <span>permitido</span>
      </PermissionGuard>);
    expect(markup).toContain("permitido");
  });

  it("renders the fallback when access is denied", () => {
    const markup = renderToStaticMarkup(
      <PermissionGuard permissions={[]} required="admin" fallback={<span>sem acesso</span>}>
        <span>conteudo</span>
      </PermissionGuard>);
    expect(markup).toContain("sem acesso");
    expect(markup).not.toContain("conteudo");
  });
});

describe("StatusBadge", () => {
  it("renders its label", () => {
    expect(renderToStaticMarkup(<StatusBadge label="Ativo" tone="success" />)).toContain("Ativo");
    expect(renderToStaticMarkup(<StatusBadge label="Cancelado" />)).toContain("Cancelado");
  });
});
