import { useRegisterSW } from "virtual:pwa-register/react";

const updateCheckMs = 30 * 60 * 1000;

export type PwaUpdate = { available: boolean; apply: () => void };

/**
 * Registra o Service Worker do tablet em modo "prompt": a versão nova fica esperando até o
 * app chamar apply(), o que só acontece pela política de updatePolicy.ts (sem pedir ao consumidor).
 */
export function usePwaUpdate(): PwaUpdate {
  const { needRefresh: [available], updateServiceWorker } = useRegisterSW({
    onRegisteredSW(_url, registration) {
      if (!registration) return;
      // Tablets ficam ligados o dia todo: procura versão nova periodicamente.
      window.setInterval(() => { if (navigator.onLine) void registration.update(); }, updateCheckMs);
    },
  });
  return { available, apply: () => { void updateServiceWorker(true); } };
}
