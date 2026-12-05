import { defineConfig } from "@playwright/test";

export default defineConfig({
  testDir: "./tests/browser",
  outputDir: "../../build/browser-results",
  reporter: [["list"], ["json", { outputFile: "../../build/evidence/browser-results.json" }]],
  fullyParallel: false,
  use: {
    baseURL: "http://127.0.0.1:4173",
    channel: "chrome",
    headless: true,
    trace: "retain-on-failure",
  },
  webServer: {
    command: "npm run preview -- --host 127.0.0.1 --port 4173 --strictPort",
    url: "http://127.0.0.1:4173",
    // Reaproveita o preview já no ar: `vite preview` serve o `dist` do disco, então um build
    // novo é visto sem reiniciar o processo — reiniciar por hábito só gasta tempo e cria
    // colisão de porta entre execuções.
    reuseExistingServer: true,
  },
});
