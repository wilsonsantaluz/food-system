import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { App } from "./App";

describe("initial application screen", () => {
  it("explains that operational functionality is not available yet", () => {
    const markup = renderToStaticMarkup(<App />);

    expect(markup).toContain("<h1>Food System</h1>");
    expect(markup).toContain("Nenhum dado operacional foi cadastrado.");
  });
});
