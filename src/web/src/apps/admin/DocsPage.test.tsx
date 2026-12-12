import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { DocsPage } from "./DocsPage";
import { docsTopics } from "./docsTopics";
describe("DocsPage", () => {
  it("explica o fluxo atual sem oferecer vídeo obsoleto", () => {
    const html = renderToStaticMarkup(<DocsPage />);
    for (const topic of docsTopics) expect(html).toContain(topic.title);
    for (const title of ["Dados do produto", "Preços e tamanhos", "Personalização", "Publicação", "Montar cardápio"])
      expect(html).toContain(title);
    expect(html).not.toContain("tutorial-cadastro-cardapio.mp4");
    expect(html).not.toContain("<video");
    expect(html).toContain("selecione a imagem nesta etapa");
    expect(html).toContain("falhas parciais");
  });
});
