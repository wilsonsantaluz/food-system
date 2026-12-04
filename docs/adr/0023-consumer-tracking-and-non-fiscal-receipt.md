# ADR-0023: Acompanhamento pelo tablet e comprovante não fiscal

- **Status:** aceito e implementado na Fase G (2026-12-04)
- **Relaciona-se:** ADR-0020, ADR-0022, `operational-web-plan.md`

## Contexto

O consumidor na mesa precisava acompanhar o preparo sem receber a timeline interna, e o
balcão/retirada precisava de um comprovante opcional com QR de acompanhamento. Qualquer solução
não podia alterar XML fiscal, reutilizar o QR da NFC-e nem aumentar a superfície de dados internos.

## Decisão

1. **Projeção de consumo:** `GET /v1/tablet/attendance` passou a devolver, por item principal e no
   agregado, apenas `received`, `awaiting_preparation`, `preparing`, `ready`,
   `partially_delivered`, `delivered` e `cancelled`, com `delivered_quantity` para a entrega
   parcial. O servidor deriva do ledger de produção; o tablet não calcula nem estima percentual,
   tempo ou previsão. Setor, funcionário, motivo, terminal, histórico e valores fiscais continuam
   fora da resposta.
2. **Sem confirmação de entrega no tablet:** entregar é ação do funcionário (KDS/salão/PDV). O
   tablet só reflete o estado do servidor e não oferece botão de entrega.
3. **Navegação do consumidor:** quatro destinos fixos — Cardápio, Meus pedidos, Chamar garçom e
   Minha conta. O carrinho continua no `CartProvider`, acima das rotas, e não é limpo ao navegar.
   Em telas estreitas, mesa/ambiente aparecem em uma segunda linha do cabeçalho para preservar
   empresa e logotipo sem reduzir o conteúdo.
4. **Configuração Desktop:** a tela `TPublicPanelForm` (Salão e mesas › Terminais › Painel
   público) edita `public_panel_settings`, reutiliza o cadastro `kind=display` para parear,
   renovar e revogar, ativa/inativa o terminal, copia o endereço `/painel` e abre a prévia no
   navegador. O controle de alterações só habilita Salvar quando há diferença real; a gravação usa
   `If-Match`.
5. **Configuração de produção:** o editor de setor expõe `attention_minutes` e
   `critical_minutes` (crítico maior que atenção e ambos entre 1 e 1440), e o cadastro de produto
   expõe `requires_preparation`. A API continua sendo a autoridade; os campos usam as mesmas
   validações do contrato.
6. **Comprovante não fiscal:** `POST /orders/{id}/tracking-receipt` exige `print_jobs.write`, aceita
   `base_url` HTTP(S) e só opera em balcão/retirada. Emite um token novo (revoga o anterior) e
   grava um trabalho `kind=tracking` com o texto "COMPROVANTE NAO FISCAL", código público, link
   `/rastreio#t=...` e a linha-marcador `[[QR:...]]`. O Desktop converte o marcador em QR Code
   ESC/POS modelo 2; sem impressora, o trabalho fica na fila para prévia/reimpressão.
7. **Tokens e reimpressão:** um novo comprovante renova o link e invalida o anterior; reimprimir o
   mesmo trabalho mantém o token até sua expiração. O token aparece apenas no conteúdo protegido do
   trabalho e nunca no log. O comprovante não altera XML, NFC-e, pagamentos ou estados fiscais.
8. **Permissões:** a emissão/revogação do token de rastreio permanece em `orders.read`, pois deriva
   de um pedido que o operador já pode ler e não amplia dados comerciais; o comprovante usa
   `print_jobs.write`. A configuração do painel continua em `terminals.read/write`.

## Consequências

- O consumidor vê o preparo real, inclusive entrega parcial e múltiplos envios, no mesmo polling
  de 15 s com pausa em segundo plano e backoff.
- O comprovante é opcional e acionado pelo operador (link de rastreio → Imprimir comprovante);
  não há impressão automática no fechamento.
- A validação física de impressoras/QR e a homologação comercial continuam pendentes. O
  rastreamento fora da rede local segue fora do escopo.
- A credencial do painel é limitada pelo `Max-Age` do cookie (renovado a cada leitura), não por um
  vencimento absoluto no servidor; a revogação é imediata na próxima requisição.
