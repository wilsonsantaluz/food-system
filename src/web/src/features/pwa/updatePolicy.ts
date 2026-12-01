import { useEffect, useState, useSyncExternalStore } from "react";

// Política de atualização do tablet (Fase 9.2): o consumidor nunca decide nem vê aviso de versão.
// A versão nova (já baixada pelo Service Worker) é aplicada sozinha quando:
//   - o tablet não está pareado (tela de pareamento: ninguém sendo atendido); ou
//   - nenhuma atividade está marcada como em andamento (pareamento, carrinho com itens, envio de
//     pedido; as Fases 9.4/9.5 marcam as suas) e a tela está sem toque há idleBeforeUpdateMs.
// Assim a recarga nunca interrompe um pedido sendo montado ou enviado.

export const idleBeforeUpdateMs = 2 * 60 * 1000;

export type UpdateState = { available: boolean; paired: boolean; busy: boolean; idleMs: number };

export function shouldApplyUpdate(state: UpdateState): boolean {
  if (!state.available || state.busy) return false;
  return !state.paired || state.idleMs >= idleBeforeUpdateMs;
}

// Atividades em andamento (chave -> ocupada). Só memória: nada vai para o armazenamento.
const busyKeys = new Set<string>();
const listeners = new Set<() => void>();

export function setActivityBusy(key: string, busy: boolean): void {
  const changed = busy ? !busyKeys.has(key) : busyKeys.has(key);
  if (!changed) return;
  if (busy) busyKeys.add(key); else busyKeys.delete(key);
  listeners.forEach(listener => listener());
}

export function isActivityBusy(): boolean {
  return busyKeys.size > 0;
}

export function useActivityBusy(): boolean {
  return useSyncExternalStore(listener => { listeners.add(listener); return () => { listeners.delete(listener); }; },
    isActivityBusy, () => false);
}

/** Marca uma atividade enquanto `busy` for verdadeiro (desmarca ao desmontar). */
export function useActivity(key: string, busy: boolean): void {
  useEffect(() => {
    setActivityBusy(key, busy);
    return () => setActivityBusy(key, false);
  }, [key, busy]);
}

/** Milissegundos desde o último toque/tecla, reavaliado a cada `tickMs`. */
export function useIdleMs(tickMs = 15_000): number {
  const [last, setLast] = useState(() => Date.now());
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const touch = () => setLast(Date.now());
    const events = ["pointerdown", "keydown", "touchstart"] as const;
    events.forEach(name => window.addEventListener(name, touch, { passive: true }));
    const timer = window.setInterval(() => setNow(Date.now()), tickMs);
    return () => {
      events.forEach(name => window.removeEventListener(name, touch));
      window.clearInterval(timer);
    };
  }, [tickMs]);
  return Math.max(0, now - last);
}
