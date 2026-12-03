# ADR-0019: abertura de atendimento de mesa pelo garçom no tablet

- **Status:** aceito
- **Data:** 2026-12-01
- **Origem:** decisão do responsável nesta conversa; ver o plano da Fase 9.7 em
  [`pwa-phase-handoff.md`](../architecture/pwa-phase-handoff.md).

## Contexto

A associação permanente entre tablet e mesa exige que o Desktop conheça a distribuição dos
aparelhos e impede o uso de qualquer tablet em qualquer mesa. O responsável definiu que o garçom
deve iniciar o atendimento no próprio tablet, identificando-se com seu código pessoal e informando
o código da mesa. O tablet fica disponível ao consumidor depois do início e retorna à identificação
quando a conta terminar.

## Decisão

- O terminal é cadastrado para a filial, sem associação operacional permanente a uma mesa.
- O início exige identidade do funcionário por PIN individual e o **identificador da mesa já
  cadastrado** (o mesmo exibido em Salão e mesas › Mesas); não há código aleatório nem QR/câmera.
  O identificador é definido no cadastro e não muda.
- A abertura e a continuidade da comanda são decisões do servidor, transacionais, auditadas e
  vinculadas ao funcionário. O cliente não escolhe IDs nem abre/libera a mesa diretamente.
- Uma comanda já aberta pode ser assumida/continuada pelo funcionário autenticado; a associação do
  responsável deve refletir-se na comanda para rastrear a gorjeta por mesa.
- O encerramento/pagamento libera a sessão temporária. Troca ou liberação antecipada exige ação
  autorizada de funcionário.
- Este ADR não define cálculo ou distribuição de gorjetas nem altera a taxa de serviço.

## Consequências

- O modelo de terminal fixo por mesa precisa de migração compatível e passa a representar um
  dispositivo da filial; a mesa pertence à sessão temporária de atendimento.
- O PIN individual continua sendo a credencial secreta. O identificador da mesa é dado operacional
  do cadastro, não segredo; a proteção contra tentativa repetida permanece no início do atendimento.
  A identificação deve ser única por estabelecimento para não haver ambiguidade no tablet.
- API, aplicação Delphi, Desktop, PWA, testes e documentação mudam em conjunto; telas continuam
  sem regras de negócio ou acesso direto à persistência.
- A implementação é a Fase 9.7 e segue o plano/critério de aceite em
  [`pwa-phase-handoff.md`](../architecture/pwa-phase-handoff.md).
