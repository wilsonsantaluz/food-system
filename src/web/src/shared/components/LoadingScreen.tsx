import { typography } from "../theme/tokens";

/** Tela de carregamento leve (sem MUI): usada enquanto o código de cada app é baixado. */
export function LoadingScreen({ label = "Carregando..." }: { label?: string }) {
  return <div role="status" aria-live="polite" style={{
    minHeight: "100vh", display: "grid", placeItems: "center", alignContent: "center", gap: 12,
    fontFamily: typography.fontFamily, fontSize: typography.sizes.bodyLarge,
  }}>
    <strong style={{ fontSize: typography.sizes.headline }}>RhemAlice-Food</strong>
    <span>{label}</span>
  </div>;
}
