// Configuração da PWA do tablet (consumida pelo vite.config.ts e pelos testes).
// Regras de segurança do cache (docs/architecture/pwa-phase-handoff.md, Fase 9.1):
// - Só o shell estático gerado pelo build entra no precache (JS/CSS/HTML/ícones).
// - Nenhuma rota de API: sem runtimeCaching; /v1 e /health ficam fora do fallback de navegação.
// - Sem skipWaiting/clientsClaim: a nova versão só assume quando o app pedir (sem interromper pedido).
import type { VitePWAOptions } from "vite-plugin-pwa";

export const brandColor = "#1e4a3b";

// /setup é a página do servidor (configuração de dispositivos), não uma rota do React: sem isto o service worker
// devolvia o index.html (PDV) a quem já abriu o tablet nessa origem. O Workbox testa caminho + query,
// por isso "?" também encerra o prefixo (/setup?platform=ipad&step=2).
export const apiNavigationDenylist = [/^\/v1(\/|$)/, /^\/health(\/|$)/, /^\/setup(\/|\?|$)/];

export const pwaOptions: Partial<VitePWAOptions> = {
  registerType: "prompt",
  injectRegister: false, // o registro é feito só pelo app do tablet (features/pwa/usePwaUpdate)
  includeAssets: ["icons/icon.svg"],
  manifest: {
    id: "/tablet",
    name: "RhemAlice-Food Autoatendimento",
    short_name: "Cardápio",
    description: "Cardápio digital e pedidos da mesa.",
    lang: "pt-BR",
    start_url: "/tablet",
    scope: "/tablet",
    display: "standalone",
    orientation: "landscape",
    background_color: "#f6f2e9",
    theme_color: brandColor,
    icons: [
      { src: "/icons/icon-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/icons/icon-512.png", sizes: "512x512", type: "image/png", purpose: "any" },
      { src: "/icons/icon-maskable-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
  },
  workbox: {
    globPatterns: ["**/*.{js,css,html,svg,png,ico,woff2}"],
    navigateFallback: "/index.html",
    navigateFallbackDenylist: apiNavigationDenylist,
    runtimeCaching: [],
    cleanupOutdatedCaches: true,
    skipWaiting: false,
    clientsClaim: false,
  },
  devOptions: { enabled: false },
};
