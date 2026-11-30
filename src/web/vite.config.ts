import react from "@vitejs/plugin-react";
import type { ProxyOptions } from "vite";
import { defineConfig } from "vitest/config";

// Integração same-origin em ambiente controlado (dev/preview): o navegador fala só com o
// Vite, que encaminha /v1 para a API local (Horse). Somente consultas (GET), login e logout
// passam; qualquer outro método é recusado aqui. O cabeçalho Origin é removido porque a
// API só aceita a própria origem ou AllowedOrigins. Produção exige HTTPS, cookie HttpOnly e CSRF
// (pendente de aprovação) - ver docs/security-proposal.md.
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

export default defineConfig({
  plugins: [react()],
  server: { host: "127.0.0.1", proxy },
  preview: { host: "127.0.0.1", proxy },
  test: {
    environment: "node",
    include: ["src/**/*.test.ts", "src/**/*.test.tsx"],
  },
});
