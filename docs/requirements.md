# Levantamento inicial de requisitos

## Contexto e escopo

O produto sera uma plataforma modular de gestao para uma rede de
churrascarias. Deve permitir multiplas empresas e estabelecimentos, inicialmente
com cada unidade operando independentemente. Esta primeira etapa prepara os
projetos e registra o levantamento; nao implementa os modulos operacionais.

## Requisitos funcionais conhecidos

- **RF-01 — Organizacoes:** preparar o produto para multiplas empresas e
  estabelecimentos.
- **RF-02 — Operacao independente:** inicialmente permitir que cada
  estabelecimento opere independentemente dos demais.
- **RF-03 — API independente:** disponibilizar uma base de servidor HTTP que
  possa ser iniciada sem o aplicativo administrativo.
- **RF-04 — Integridade:** disponibilizar uma verificacao HTTP de integridade
  para monitoramento local.

As diretrizes atuais da Etapa 3 estao em `phase-3-implementation.md`, autorizadas
pelo responsavel em 2026-11-28. Elas prevalecem sobre as hipoteses anteriores
somente nos pontos expressamente definidos; implementacao e contrato nao sao sinonimos.

- **RF-05 — Hierarquia:** grupo economico 1:N empresas 1:N estabelecimentos,
  com GUIDs globais e CNPJ opcional do estabelecimento separado da chave.
- **RF-06 — Acesso:** identidade local a instalacao, vinculos explicitos,
  RBAC configuravel, auditoria e isolamento no servidor antes de CRUD comercial.
- **RF-07 — Catalogo:** compartilhado somente dentro da empresa; disponibilidade
  e precos especificos por estabelecimento/canal/vigencia.
- **RF-08 — Salao:** ambientes por estabelecimento e mesas identificadas por
  ambiente, sem confundir cadastro fisico com estados de atendimento.
- **RF-09 — Clientes:** VCL e o administrativo principal; React prioriza consultas
  e interfaces operacionais autorizadas para tablets, celulares e cardapios.

Vendas, cozinha, caixa, financeiro, fiscal e sincronizacao permanecem fora do escopo.

### RF-10 — Estado das ações de edição no Desktop (aprovado em 2026-12-03)

Origem: solicitação expressa do responsável ao testar os botões Salvar/Cancelar.
Aplica-se aos editores de cadastro do Desktop que oferecem essas ações.

- **Salvar:** habilitado somente quando existem dados novos ou alterações
  pendentes de gravação. Abrir um registro existente não constitui alteração.
  Restaurar os valores originais deve desabilitar Salvar novamente. Carregar
  dados, selecionar uma linha ou alternar o tema não torna o registro alterado.
- **Cancelar:** permanece habilitado enquanto o editor estiver aberto, inclusive
  sem alterações, pois também fecha a edição e retorna à consulta. Não depende
  do estado de Salvar e não grava dados.
- A existência de alterações não dispensa as validações dos campos, permissões
  e resposta da API. Falha de gravação preserva os dados pendentes para correção
  e nova tentativa; impedir envios duplicados durante a gravação.

Detalhes e critérios de aceite em
[desktop-crud-lifecycle.md](standards/desktop-crud-lifecycle.md).
**Situação:** implementado nos 17 editores administrativos do controller comum
e nos diálogos Terminal/Estação. Testes e limites da validação em
[desktop-editor-actions-validation.md](architecture/desktop-editor-actions-validation.md).
O aceite visual do responsável e a validação em outros DPI permanecem pendentes.

## Requisitos nao funcionais conhecidos

- **RNF-01 — Arquitetura:** monolito modular com separacao entre dominio,
  aplicacao, infraestrutura, API, clientes e testes.
- **RNF-02 — Isolamento:** clientes acessam persistencia exclusivamente pelos
  servicos da aplicacao; nenhuma interface conecta diretamente ao banco.
- **RNF-03 — Qualidade:** utilizar SOLID, abstracoes de repositorio, injecao de
  dependencia explicita, testes automatizados e migracoes versionadas do banco.
- **RNF-04 — Persistencia:** usar SQL parametrizado e transacoes para operacoes
  financeiras; representar valores monetarios com precisao fixa.
- **RNF-05 — Evolucao:** preparar identificadores globais, suporte a filiais,
  auditoria, permissoes e idempotencia para pedidos.
- **RNF-06 — Operacao local:** funcionalidades operacionais nao devem depender
  de acesso a servicos da internet.
- **RNF-07 — Plataforma:** Delphi 13 Florence, VCL, Horse + HTTP.sys, Trysil/FireDAC,
  Firebird 5 Embedded, React, TypeScript, Vite, PWA e DUnitX (ADR-0015/0016).
- **RNF-08 — Dependencias:** nao introduzir dependencias comerciais sem
  aprovacao.

## Hipoteses e decisoes pendentes

- A hierarquia foi definida pela Etapa 3. O responsavel aprovou CNPJ unico na
  instalacao inclusive entre empresas e inativos. Transferencias entre pais e
  procedimentos de exclusao/reorganizacao ainda exigem refinamento.
- Ainda nao foram definidas regras de cadastro, exclusao, estados ou campos
  obrigatorios para entidades de negocio.
- A Etapa 3 define a direcao de autenticacao/autorizacao. Expiracao de sessao,
  limites de tentativa e recuperacao foram aprovados nesta conversa e registrados
  em `security-proposal.md`. A verificacao `/health` nao fornece autenticacao nem
  acesso a dados comerciais.
- Nenhum prazo de retencao de dados, meta de disponibilidade ou volume de
  operacoes foi informado.
- A versao, as restricoes de licenciamento e a distribuicao do Horse precisam
  ser confirmadas antes de adicionar sua dependencia.
- Prazos fiscais, emissores autorizados e fluxos de integracao fiscal ainda
  nao foram especificados.

Nenhuma dessas hipoteses deve ser tratada como regra de negocio aprovada.

## Atualizacao de escopo operacional - 2026-11-30

A exclusao de vendas/caixa/fiscal acima descreve a baseline da Etapa 3. O plano
posterior `proposals/consumer-orders-study.md`, detalhado em
`architecture/phase-handoff.md`, autoriza a implementacao incremental de pedidos,
caixa, clientes, delivery, complementos, impressao, divisao de conta e NFC-e.
A solicitacao atual e continuar esse plano. Integracoes externas, estoque e
sincronizacao continuam fora dele. Implementar uma fase nao comprova homologacao
operacional ou fiscal de todas as demais.

## Atualizacao operacional do salao - 2026-12-01

A Fase 9.7 foi autorizada: o garcom inicia o atendimento no tablet com PIN pessoal e codigo curto
da mesa digitado; o terminal passa a ser da filial, e nao de uma mesa permanente. A API abre ou
associa a comanda, registra o responsavel e libera a sessao apos encerrar/pagar. O plano detalhado,
contratos a implementar e criterios de aceite estao em
`docs/architecture/pwa-phase-handoff.md` (Fase 9.7) e ADR-0019. Essa autorizacao nao define calculo
nem distribuicao de gorjetas.
