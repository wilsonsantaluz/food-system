/**
 * Corpo enviado ao servidor ao criar ou editar um terminal do salão.
 *
 * O terminal é um aparelho com identidade própria: a mesa de atendimento vem da sessão do
 * garçom e nunca do cadastro do aparelho. Este payload existe para impedir que um campo de
 * mesa volte a ser exigido ou enviado pela interface (regressão corrigida na revisão da
 * interface administrativa).
 */
export type TerminalPayload = { name: string; active: boolean };

export function terminalPayload(name: string, active: boolean): TerminalPayload {
  return { name: name.trim(), active };
}
