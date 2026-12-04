# ADR-0022: Painel público e rastreamento individual

- **Status:** aceito e implementado na Fase F (2026-12-04)
- **Relaciona-se:** ADR-0020, ADR-0021, `operational-web-plan.md`

## Contexto

O painel precisa ser exibido em TVs/navegadores sem sessão administrativa. O rastreamento do
pedido precisa ser individual, impossível de enumerar e utilizável por celular. Nenhuma entidade
comercial, valor, dado pessoal, ator ou motivo interno pode chegar ao consumidor.

## Decisão

1. **Credencial do painel:** o mesmo cadastro de `table_terminals` recebeu `kind='display'`.
   Continua usando código temporário de pareamento, hash do segredo no banco, revogação e
   renovação; o cookie `rf_panel` é HttpOnly, SameSite=Strict e Secure em HTTPS, restrito a
   `/v1/public/panel`. A credencial de display não é aceita nas rotas `/v1/tablet/*`.
2. **Projeção própria:** o painel consulta uma agregação por pedido de `production_items`
   (contagens e tempos), filtrada por canal configurado. Não devolve id interno, itens, cliente,
   valores, pagamentos, eventos, funcionários ou motivos. O React não recebe dados para filtrar
   por conta própria além dos campos públicos.
3. **Identificação pública:** usa a senha de balcão/retirada quando existe; entrega usa
   `D<order_number>`; demais casos usam o número do pedido. O identificador exibido não autoriza
   consulta. O token de rastreamento é a única credencial do pedido.
4. **Token de rastreamento:** 256 bits de entropia, somente SHA-256 no banco, escopo de um pedido,
   expiração absoluta configurável (padrão 7 dias) e limite de 24h após a entrega (configurável).
   O token viaja no fragmento `/rastreio#t=...`, é trocado por cookie HttpOnly restrito a
   `/v1/public/tracking` e o fragmento é removido. Tokens inválidos/expirados/revogados recebem
   404 genérico; tentativas inválidas são limitadas por IP/origem.
5. **Estado público:** derivado dos itens ativos. `received` (todos aguardando), `preparing`
   (qualquer preparo ou mistura de pronto com pendente), `ready` (nenhum item aguardando/preparando),
   `delivered` (todos entregues) e `cancelled` (nenhum item ativo). Pagamento não define produção;
   fechamento financeiro com produção pendente continua visível. Pronto não desaparece por tempo;
   entregue permanece por `remain_seconds`.
6. **Timeline pública:** agrega somente `created`, `started`, `ready`, `delivered` e, quando todo o
   pedido está cancelado, `cancel_authorized`, com horário do servidor e rótulos públicos. Não
   expõe ator, terminal, motivo, autorização, pagamento ou fiscal.
7. **Configuração:** `public_panel_settings` por filial (modo, tema, canais, intervalos, áudio,
   mensagem, validade). A API usa `terminals.read/write`; a tela Desktop é a configuração administrativa. A
   emissão do rastreio passou a `tracking.issue/revoke` na Fase H (ADR-0024). O painel não tem CRUD nem login.
8. **Sincronização:** polling inicial de 4s, pausa em aba oculta pelo React Query, recuperação de
   snapshot, reconexão/backoff e indicação de leitura desatualizada. Sem SSE/WebSocket.
9. **Áudio:** opt-in explícito com Web Audio local; nunca toca antes da autorização e só para um
   `ready` novo; recarregar/reconectar não repete alertas antigos.

## Consequências

- O painel e o rastreamento funcionam na rede local sem internet e sem expor a API.
- O QR Code é gerado localmente no Web (biblioteca `qrcode`) apontando para o endereço em uso.
  Se o operador estiver em `localhost`, a interface avisa que o link não vale para outro aparelho.
- A configuração do painel ganhou tela Desktop na Fase G (`Salão e mesas › Terminais › Painel
  público`), incluindo pareamento/renovação/revogação da TV, endereço e prévia. Ver ADR-0023.
- Rastreamento remoto de delivery fora da rede continua fora do escopo e exigirá uma solução
  pública/SSO aprovada em fase posterior.
