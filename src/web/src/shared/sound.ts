// Alerta sonoro das telas operacionais (cozinha e painel).
import { useEffect, useRef } from "react";

let context: AudioContext | null = null;

/** Libera o contexto no primeiro gesto do operador, conforme a política de autoplay do navegador. */
export function unlockAlertAudio(): void {
  try {
    context ??= new AudioContext();
    if (context.state === "suspended") void context.resume().catch(() => undefined);
  } catch { /* áudio indisponível não pode derrubar a tela */ }
}

/** Toca o alerta operacional após liberar o contexto de áudio do navegador. */
export function playAlert(): void {
  try {
    unlockAlertAudio();
    if (!context) return;
    // Dois toques, para ser ouvido em ambiente de cozinha.
    for (const [delay, frequency] of [[0, 880], [0.35, 1175]]) {
      const start = context.currentTime + delay;
      const oscillator = context.createOscillator();
      const gain = context.createGain();
      oscillator.frequency.value = frequency;
      gain.gain.setValueAtTime(0.0001, start);
      gain.gain.exponentialRampToValueAtTime(0.6, start + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.3);
      oscillator.connect(gain);
      gain.connect(context.destination);
      oscillator.start(start);
      oscillator.stop(start + 0.32);
    }
  } catch { /* áudio indisponível não pode derrubar a tela */ }
}

/**
 * Toca quando surge um identificador novo. `ids` undefined = ainda carregando; a primeira
 * leitura de cada `scope` só registra o que já existia (inclusive lista vazia).
 */
export function useArrivalAlert(ids: string[] | undefined, enabled: boolean, scope = ""): void {
  const seen = useRef<{ scope: string; ids: Set<string> } | null>(null);
  const key = ids === undefined ? null : [...ids].sort().join("|");
  useEffect(() => {
    if (key === null) return;
    const current = key ? key.split("|") : [];
    const previous = seen.current;
    seen.current = { scope, ids: new Set(current) };
    if (enabled && previous && previous.scope === scope && current.some(id => !previous.ids.has(id))) {
      playAlert();
    }
  }, [key, enabled, scope]);
}
