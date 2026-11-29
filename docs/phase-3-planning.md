# Etapa 3 — Preparação dos módulos cadastrais

**Status: planejamento para validação; implementação comercial não autorizada por este documento.**

Atualização em 2026-11-28: `phase-3-implementation.md` e a solicitação do
responsável autorizam o avanço incremental. Este documento permanece como histórico
de refinamento; a autorização nova e as aprovações registradas em `security-proposal.md`
prevalecem nos pontos já definidos. Consultar os relatórios de cada incremento para
distinguir contrato planejado de comportamento efetivamente implementado.

## Base confirmada

O produto deve preparar múltiplas empresas e estabelecimentos, inicialmente com
operação independente por unidade. Clientes acessam a API, não o SQLite.
Identificadores globais e evolução para filiais/auditoria fazem parte das restrições
de arquitetura. Os campos, vínculos e comportamentos comerciais ainda não foram
aprovados em `requirements.md` e `business-rules.md`.

A infraestrutura disponível inclui migrações, unidade de trabalho, API local Indy,
shell VCL em frames, cliente de health e protótipo React. A tabela `schema_migrations`
é a única tabela de produção criada até agora. O tipo de domínio `TCompany` da
fundação não equivale a um cadastro ou contrato aprovado de empresas.

## Matriz de refinamento

Os exemplos abaixo são candidatos para discussão, não campos obrigatórios,
restrições, políticas de exclusão ou relações já decididas.

| Módulo | Objetivo proposto | Informações candidatas | Decisões bloqueadoras |
|---|---|---|---|
| Empresas | Identificar organizações atendidas | Identificador, nome, identificação documental | Empresa legal x grupo econômico; cardinalidade; documentos e sua unicidade; escopo de compartilhamento e desativação |
| Filiais | Identificar estabelecimentos que operam independentemente | Identificador, nome de exibição, referência à empresa, localização | Vínculo e transferência de empresa; limites de isolamento; identificação local/global; dados comuns e específicos |
| Usuários | Representar pessoas que terão acesso ao produto | Identificador, nome de exibição, identidade de acesso e vínculos | Identidade por empresa ou global; filiais acessíveis; perfis/permissões; ativação/recuperação; sessões; privacidade |
| Categorias | Organizar a apresentação de produtos | Identificador, nome, ordem de apresentação | Escopo por empresa/filial; hierarquia; nomes repetidos; uso em múltiplos cardápios; inativação com vínculos |
| Produtos | Identificar itens que poderão ser ofertados | Identificador, descrição, referências de categoria e unidade | Produto x variação/composição; múltiplas categorias; disponibilidade por filial; preço e precisão; estoque e fiscal fora de escopo até especificação |
| Cardápios | Agrupar a oferta apresentada a cada operação | Identificador, nome e referências de itens | Vários cardápios por filial/canal; vigência; ordenação; vínculo produto/item; preço de oferta; disponibilidade e publicação |
| Mesas | Identificar locais de atendimento | Identificador, identificação exibida e referência de estabelecimento | Unicidade por filial/salão; capacidade; agrupamento; mudança de identificação; estados e transições; vínculo futuro a atendimento |

Não copiar os estados “Livre / Em uso / Reserva” do dashboard para o domínio.
Não transformar os campos ilustrativos do formulário-base em requisitos.
Não tratar um nome de usuário como senha nem criar credenciais padrão.

## Artefatos a aprovar por módulo

1. Fonte e responsável pela aprovação das regras, com exemplos concretos de uso.
2. Glossário e fronteiras: proprietário de cada informação e vínculos entre módulos.
3. Campos, formatos, obrigatoriedade, unicidade, estados e tratamento de alterações
   e exclusões, incluindo registros já referenciados.
4. Matriz de acesso e isolamento: quem pode listar, consultar e alterar, em qual
   empresa/filial, e quais testes de negação deverão existir.
5. Contrato HTTP: recursos, operações, payloads, identificadores, códigos de erro,
   paginação, filtros, concorrência e versão. Não publicar endpoints de CRUD por
   convenção antes dessa aprovação.
6. Contrato de aplicação e repositório; migrações numeradas imutáveis; transações
   e restrições de integridade coerentes com os casos aprovados.
7. Fluxos VCL/React com estados de carregamento, vazio, erro e confirmação quando
   exigida pelas regras. Persistência é confirmada somente pela resposta real da API.
8. Exemplos de aceite positivos e negativos, com dados sintéticos reproduzíveis.

## Sequência proposta, condicionada às decisões

1. Refinar empresas e filiais junto ao modelo de isolamento. Aprovar cardinalidades
   antes de escolher chaves estrangeiras ou filtros de repositório.
2. Refinar usuários, autenticação e autorização com `security-proposal.md`.
   Aprovar os contratos de segurança antes de disponibilizar endpoints comerciais,
   inclusive cadastros de empresas e filiais.
3. Entregar uma fatia vertical pequena de empresas/filiais: domínio, aplicação,
   infraestrutura, API, testes e cliente, respeitando os contratos aprovados.
4. Refinar e implementar categorias e produtos, separando a identificação cadastral
   de regras de preços, estoque, composição e tributação ainda indefinidas.
5. Refinar cardápios a partir dos vínculos aprovados com produtos e filiais.
6. Refinar mesas; separar cadastro físico de mesa do ciclo de vida de atendimento.
   Pedidos, comandas, reservas e movimentações não decorrem automaticamente disso.

Essa sequência não define prioridade de negócio; pode ser revista após validação.

## Critérios de aceite propostos

- Cada comportamento comercial tem referência a uma regra aprovada e teste relevante.
- Migrations preservam dados aprovados, verificam checksum e desfazem falhas suportadas.
- Nenhum formulário executa SQL e nenhum cliente usa conexão SQLite.
- API e serviços testam acesso cruzado entre empresas/filiais e operações não permitidas,
  segundo a política que vier a ser aprovada.
- Interfaces distinguem erro, carregamento, ausência de dados e persistência confirmada.
- Tema e navegação continuam funcionando sem rede; operações que exigem API apresentam
  indisponibilidade real, sem sucesso local simulado ou sincronização inventada.
- Testes Delphi, integração HTTP, Vitest, Playwright e builds permanecem aprovados.
- Valores monetários, caso entrem no escopo aprovado, usam precisão fixa e transações;
  os textos monetários do dashboard atual são somente exemplos visuais.

## Exclusões até novos requisitos

Não implementar nesta preparação vendas, caixa, pagamentos, gorjetas, estoque,
tributação, emissão fiscal, cozinha, delivery, descontos, cancelamentos ou sincronização.
Retenção/auditoria, backup, concorrência, volumes esperados e recuperação de desastre
também precisam de definição. Abrir o Indy para acesso remoto depende de aprovação
explícita da implantação, TLS e controles de acesso.
