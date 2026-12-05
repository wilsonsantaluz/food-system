# Food System — domínio de estoque
Status: especificação proposta para implementação; nomes lógicos devem ser adaptados às convenções existentes. Não representa código já implementado.

## Objetivo
Controlar prioritariamente bebidas e mercadorias de revenda, sem obrigar restaurantes a cadastrar receitas. Operação local offline, Delphi 13, DDD/Clean, Trysil, SQLite e portabilidade SQL Server. React consome API; VCL não contém regras.

## Mapeamento funcional
| Comportamento | Exemplo | Movimento |
|---|---|---|
| NONE | prato grelhado sem ficha | nenhum |
| DIRECT | cerveja, água, vinho | baixa do próprio SKU |
| RECIPE | prato ou coquetel com ficha opcional | baixa dos insumos |
| BATCH | sobremesa produzida antecipadamente | produção consome insumos e gera saldo; venda baixa acabado |
Insumos podem existir no catálogo sem aparecer no cardápio. Produtos existentes migram para NONE; ativação explícita e inventário inicial. Não gerar baixas retroativas.

## Modelo lógico
- StockPolicy: ProductId, modo, unidade base, mínimo, política de negativo; configuração por filial quando necessário.
- Warehouse: empresa, filial, código, nome, ativo; depósito padrão por filial.
- StockBalance: empresa/filial/depósito/produto, quantidade física, reservada, custo médio, versão; chave única.
- StockMovement: ID, escopo, produto, depósito, tipo, quantidade assinada, custo unitário histórico, data efetiva, data registro, usuário, motivo, origem, ID de linha de origem, chave idempotente, movimento revertido. Imutável após efetivação.
- UnitConversion: produto, unidade comercial, fator positivo para unidade base; snapshot na movimentação.
- StockReservation: item do pedido, depósito, quantidade, estado, versão.
- InventoryCount e linhas: saldo de referência, contado, diferença, versão, responsável, estado.
- GoodsReceipt e linhas: fornecedor, documento, produto, unidade, quantidade, custo, chave NF-e opcional, estado.
- Transfer e linhas: origem/destino, produto, quantidade, estado.
- Recipe e RecipeLine: produto, versão, rendimento, insumo, quantidade base, perdas previstas; impedir ciclos.
- ProductionBatch: receita/versionamento, quantidade produzida, consumos reais, custo e estado.
Usar decimais de precisão definida (não float), IDs e padrões de auditoria existentes. SQLite deve preservar precisão via representação adequada; testar equivalência futura SQL Server. Saldo é projeção transacional do razão; reconciliar por soma. Sem exclusão física de histórico.

## Fluxos e invariantes
Compra: rascunho -> confirmação -> entrada única. XML NF-e: importar para rascunho, mapear fornecedor/SKU/unidade, validar chave e duplicidade, conferir quantidades e custos, confirmar explicitamente; parser seguro sem entidades externas. Não emitir documento fiscal automaticamente.
Venda: reservar ao confirmar pedido quando aplicável; baixar na entrega/consumo, ou na finalização caso não exista evento de entrega; escolher um único gatilho por fluxo existente. Nunca baixar novamente na emissão NFC-e. Disponível = físico - reservado. Cancelamento antes da entrega libera reserva; após entrega não repõe automaticamente: devolução física autorizada ou perda, sem dupla baixa. Estorno financeiro não equivale a retorno físico. Alterações de quantidade usam diferenças. Snapshot de receita e conversão por item.
Perda/quebra/consumo interno: saída com motivo obrigatório. Inventário: contagem e confirmação com ajuste pela diferença; detectar movimentos concorrentes e exigir reconciliação antes de confirmar. Transferência local: duas pernas atômicas, mesmo custo; entre filiais da mesma empresa com autorização bilateral; não misturar empresas. Produção: consumo e entrada atômicos; receita opcional para pratos sem controle.
Custo médio: entradas ponderam custo pelo saldo positivo; saídas preservam custo vigente; devolução usa custo histórico; transferências preservam custo de origem. Se negativo autorizado, sinalizar custo provisório e definir reconciliação quando houver reposição; nunca dividir por zero. Custo gerencial não substitui escrituração fiscal. Estornos são movimentos compensatórios vinculados, limitados ao original.
Concorrência: transação única para saldo, razão, reserva e mudança de estado de origem quando no mesmo banco; restrições únicas de idempotência e controle de versão/lock apropriado; retry seguro. Se fronteira assíncrona inevitável, outbox persistente e consumidor idempotente. Escopo empresa/filial obtido da autenticação e autorização server-side. Estoque negativo bloqueado por padrão para produtos controlados; exceção configurável e auditada. Não bloquear pratos NONE.

## Casos de uso e contratos lógicos
Consultar saldos/disponibilidade, extrato por produto/período, configurar política e conversões, listar depósitos, registrar/confirmar entrada, importar XML, reservar/liberar/consumir, registrar perda, iniciar/contar/confirmar inventário, transferir, estornar, manter ficha técnica, registrar produção. Rotas sugeridas sob /v1/stock: balances, movements, warehouses, policies, receipts, inventories, transfers, recipes, production-batches. Usar convenções reais de DTO, autenticação, erros e rotas; comandos explícitos de confirmação, não CRUD genérico de movimentos. Permissões distintas para leitura, entrada, ajuste, transferência, custo, estorno e configuração.

## UI administrativa
Menu Estoque: visão geral (saldo baixo, ruptura, valor), saldos, entradas, movimentações, perdas, inventários, transferências, depósitos, fichas técnicas e produção. Grid compartilhado, filtros locais inicialmente, modal de cadastro/edição, confirmação de ações irreversíveis. Documentos complexos podem usar modal amplo com grid de itens. Histórico somente leitura. Produto: seção opcional de estoque com modo, unidade, mínimo, conversões. Não mostrar custos ao tablet/garçom sem autorização. Disponibilidade do cardápio respeita política e saldo disponível, sem alterar regras existentes de preço/cardápio. Atualizar dados após comandos e exibir erros reais da API.

## Matriz de implementação e aceite
| ID | Entrega | Aceite |
|---|---|---|
| ST01 | Políticas, depósitos, migração | legado intacto, NONE padrão, isolamento |
| ST02 | Razão, saldo, conversões e custo | 10 caixas x 12 = 120; saldo reconciliável |
| ST03 | Entrada manual/XML | confirmar duas vezes não duplica; XML duplicado rejeitado |
| ST04 | Integração pedido/venda | concorrência última unidade; reserva, entrega e cancelamento corretos; NFC-e sem baixa dupla |
| ST05 | Perdas, inventário e estorno | motivo obrigatório; concorrência detectada; compensação rastreável |
| ST06 | Transferências | duas pernas atômicas; falha não deixa saldo parcial |
| ST07 | Fichas e produção | NONE funciona sem receita; RECIPE consome insumos; BATCH gera acabado; ciclos rejeitados |
| ST08 | React e permissões | fluxos reais, filtros, modais, estados vazios/erro, sem mocks |
| ST09 | Indicadores e regressão | mínimo, ruptura, custo, reconciliação; testes existentes preservados |
Todos os IDs integram a mesma entrega, com commits incrementais. Testes DUnitX e Vitest focados por mudança; validate.py fast/regression conforme regras existentes; full uma vez no fechamento se aplicável. Testar migração em cópia de banco real, nunca apagar banco existente. Sem benchmarks repetitivos.

## Instrução ao executor
Ler CLAUDE.md, skills, guardrails, mocks e este documento antes de alterar código. Mapear cada ID para unidades Delphi, migrações, endpoints, componentes React e testes efetivamente implementados em checklist de execução. Reutilizar entidades e serviços existentes; nomes acima são conceituais. Não fazer auditoria geral nem refatoração cosmética VCL. Resolver integração com estados reais do pedido pontualmente; registrar decisões e divergências neste documento ou ADR vinculado. Não declarar concluído item sem evidência. Trabalhar em paralelo com migração administrativa web, coordenando arquivos compartilhados e integrando commits sem sobrescrever trabalho alheio. Não publicar release sem validação e autorização conforme fluxo do projeto.
