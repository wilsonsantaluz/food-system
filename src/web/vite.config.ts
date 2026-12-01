import react from "@vitejs/plugin-react";
import { readFileSync } from "node:fs";
import type { ProxyOptions } from "vite";
import { VitePWA } from "vite-plugin-pwa";
import { defineConfig } from "vitest/config";
import { pwaOptions } from "./src/features/pwa/config";
import { proxyAllows, proxyKeepsCookie } from "./src/shared/api/proxyRules";

// Integração same-origin em ambiente controlado (dev/preview): o navegador fala só com o
// Vite, que encaminha /v1 para a API local (Horse). Regras em src/shared/api/proxyRules.ts:
// administrativo só consulta/login/logout sem cookies; /v1/tablet/ com todos os métodos e o
// cookie HttpOnly do terminal (a API continua exigindo credencial, anti-CSRF e escopo).
// O Origin é removido porque a API só reconhece a própria origem ou AllowedOrigins; ela vê o
// proxy em loopback, único lugar onde aceita o tablet por HTTP sem TabletAllowHttp.
// Produção não usa o Vite: React publicado pelo próprio servidor (WebRoot) atrás do proxy HTTPS.
const apiPort = Number(process.env.RHEMALICE_FOOD_API_PORT ?? "8090");

const proxy: Record<string, ProxyOptions> = {
  "/v1": {
    target: `http://127.0.0.1:${apiPort}`,
    changeOrigin: true,
    configure: server => {
      server.on("proxyReq", (proxyReq, req, res) => {
        const path = (req.url ?? "").split("?")[0];
        proxyReq.removeHeader("origin");
        if (!proxyKeepsCookie(path)) proxyReq.removeHeader("cookie");
        if (!proxyAllows(req.method ?? "", path)) {
          res.writeHead(405, { "Content-Type": "application/json" });
          res.end(JSON.stringify({ error: "method_not_allowed_in_web_client" }));
          proxyReq.destroy();
        }
      });
    },
  },
};

const version = (JSON.parse(readFileSync(new URL("./package.json", import.meta.url), "utf8")) as { version: string }).version;

export default defineConfig({
  plugins: [react(), VitePWA(pwaOptions)],
  define: { __APP_VERSION__: JSON.stringify(version) },
  server: { host: "127.0.0.1", proxy },
  preview: { host: "127.0.0.1", proxy },
  build: {
    rollupOptions: {
      output: {
        // MUI e emotion só no pacote do tablet; React/Router em pacote comum com cache longo.
        manualChunks: { react: ["react", "react-dom", "react-router-dom"] },
      },
    },
  },
  test: {
    environment: "node",
    include: ["src/**/*.test.ts", "src/**/*.test.tsx"],
  },
});
