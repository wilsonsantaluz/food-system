import react from "@vitejs/plugin-react";
import { readFileSync } from "node:fs";
import type { ProxyOptions } from "vite";
import { VitePWA } from "vite-plugin-pwa";
import { defineConfig } from "vitest/config";
import { pwaOptions } from "./src/features/pwa/config";

// Integração same-origin em ambiente controlado (dev/preview): o navegador fala só com o
// Vite, que encaminha /v1 para a API local (Horse). Somente consultas (GET), login e logout
// passam; qualquer outro método é recusado aqui. O cabeçalho Origin é removido porque a
// API só aceita a própria origem ou AllowedOrigins. Produção: React publicado pelo próprio
// servidor (WebRoot) atrás do proxy HTTPS - ver docs/deployment.md.
// Fase 9.2: liberar aqui somente o prefixo /v1/tablet/ (escritas do autoatendimento) e deixar
// de remover o cookie nessas rotas (credencial HttpOnly do terminal). O proxy não substitui a
// autorização do backend. Ver docs/architecture/pwa-phase-handoff.md.
const apiPort = Number(process.env.RHEMALICE_FOOD_API_PORT ?? "8090");
const allowed = (method: string, url: string) =>
  method === "GET" || (url === "/v1/sessions" && method === "POST") ||
  (url === "/v1/sessions/current" && method === "DELETE");

const proxy: Record<string, ProxyOptions> = {
  "/v1": {
    target: `http://127.0.0.1:${apiPort}`,
    changeOrigin: true,
    configure: server => {
      server.on("proxyReq", (proxyReq, req, res) => {
        proxyReq.removeHeader("origin");
        proxyReq.removeHeader("cookie");
        if (!allowed(req.method ?? "", (req.url ?? "").split("?")[0])) {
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
