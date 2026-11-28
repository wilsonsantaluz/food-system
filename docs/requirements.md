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

Os modulos de empresas e filiais, usuarios, produtos, cardapios, salao,
cozinha, caixa, financeiro e demais dominios previstos estao registrados em
`roadmap.md`; seus comportamentos ainda nao foram especificados.

## Requisitos nao funcionais conhecidos

- **RNF-01 — Arquitetura:** monolito modular com separacao entre dominio,
  aplicacao, infraestrutura, API, clientes e testes.
- **RNF-02 — Isolamento:** clientes acessam persistencia exclusivamente pelos
  servicos da aplicacao; nenhuma interface conecta diretamente ao banco.
- **RNF-03 — Qualidade:** utilizar SOLID, abstracoes de repositorio, injecao de
  dependencia explicita, testes automatizados e migracoes SQLite versionadas.
- **RNF-04 — Persistencia:** usar SQL parametrizado e transacoes para operacoes
  financeiras; representar valores monetarios com precisao fixa.
- **RNF-05 — Evolucao:** preparar identificadores globais, suporte a filiais,
  auditoria, permissoes e idempotencia para pedidos.
- **RNF-06 — Operacao local:** funcionalidades operacionais nao devem depender
  de acesso a servicos da internet.
- **RNF-07 — Plataforma:** Delphi 13 Athens, VCL, Horse a confirmar, FireDAC,
  SQLite, React, TypeScript, Vite, PWA e DUnitX.
- **RNF-08 — Dependencias:** nao introduzir dependencias comerciais sem
  aprovacao.

## Hipoteses e decisoes pendentes

- O vinculo e a cardinalidade entre empresa, filial e grupos economicos nao
  foram definidos.
- Ainda nao foram definidas regras de cadastro, exclusao, estados ou campos
  obrigatorios para entidades de negocio.
- Autenticacao, autorizacao, ciclo de vida de sessao e politica de credenciais
  aguardam definicao. A verificacao `/health` nao fornece autenticacao nem
  acesso a dados comerciais.
- Nenhum prazo de retencao de dados, meta de disponibilidade ou volume de
  operacoes foi informado.
- A versao, as restricoes de licenciamento e a distribuicao do Horse precisam
  ser confirmadas antes de adicionar sua dependencia.
- Prazos fiscais, emissores autorizados e fluxos de integracao fiscal ainda
  nao foram especificados.

Nenhuma dessas hipoteses deve ser tratada como regra de negocio aprovada.
