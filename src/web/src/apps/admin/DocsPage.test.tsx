import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { DocsPage } from "./DocsPage";
import { DOCS_VIDEO_BASE, docsTopics } from "./docsTopics";

describe("DocsPage", () => {
  it("lista os tópicos e abre o tutorial com o vídeo do servidor de releases", () => {
    const html = renderToStaticMarkup(<DocsPage />);
    for (const topic of docsTopics) expect(html).toContain(topic.title);
    expect(html).toContain(`src="${DOCS_VIDEO_BASE}/tutorial-cadastro-cardapio.mp4"`);
    expect(html).toContain("Disponível no cardápio");
  });

  it("o primeiro tópico é o tutorial em vídeo e todo vídeo tem arquivo e duração", () => {
    expect(docsTopics[0].video?.file).toMatch(/\.mp4$/);
    for (const topic of docsTopics) if (topic.video) expect(topic.video.duration).not.toBe("");
  });
});
