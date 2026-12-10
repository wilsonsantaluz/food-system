// Códigos de cartão-comanda usados neste tablet no atendimento atual (só na memória da tela): "Meus pedidos"
// os oferece como atalho. Quando o atendimento termina (`ended` muda) ou a tela recarrega, a lista zera,
// para o próximo cliente da mesa não ver as comandas do anterior.
const maxRecent = 8;
let state = { ended: 0, codes: [] as string[] };

export function recentTabCodes(ended: number): string[] {
  return state.ended === ended ? state.codes : [];
}

export function rememberTabCode(code: string, ended: number): void {
  const current = state.ended === ended ? state.codes : [];
  const next = [code, ...current.filter(item => item.toLowerCase() !== code.toLowerCase())].slice(0, maxRecent);
  state = { ended, codes: next };
}
