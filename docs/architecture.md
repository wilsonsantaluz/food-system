# Arquitetura

## Estilo

Monolito modular composto por um servidor API independente e clientes
Windows e web. Os limites entre modulos devem permanecer explicitos para
permitir substituicao e evolucao sem acesso direto a detalhes de persistencia.

## Componentes e responsabilidades

- **Domain:** entidades, objetos de valor, regras confirmadas e interfaces de
  repositorio; nao depende de VCL, HTTP ou FireDAC.
- **Application:** casos de uso, coordenacao de dominio e transacoes; recebe
  dependencias por injecao explicita.
- **Infrastructure:** adaptadores FireDAC, repositorios, SQLite, migracoes e
  integracoes externas.
- **API Server:** adaptadores HTTP; transforma requisicoes em operacoes da
  aplicacao. O Delphi fornece nesta etapa uma rota de integridade minima.
- **Desktop:** executavel administrativo VCL independente, com formulario shell,
  paginas TFrame desenhadas em .dfm (ADR-0007), ThemeManager e cliente HTTP de health.
  Formularios nao implementam regras de negocio nem acessam o banco diretamente.
  Nesta etapa as paginas exibem somente dados ficticios e nao persistem cadastros.
- **Web Clients:** interfaces React/TypeScript e futura PWA; comunicam-se pela
  API, nunca diretamente com SQLite.
- **Automated Tests:** testes DUnitX para codigo Delphi e Vitest para frontend.

## Fluxo e persistencia

Clientes -> API/servicos de aplicacao -> dominio e interfaces de repositorio ->
adaptadores FireDAC -> SQLite local.

O SQLite/FireDAC esta implementado na Infrastructure com uma conexao por
unidade de trabalho. Application expoe `IUnitOfWork` sem tipos FireDAC; futuros
repositorios recebem a conexao na composicao da infraestrutura. O esquema e os
casos de uso comerciais permanecem por implementar. Migracoes tem versao monotona,
checksum SHA-256 e aplicacao transacional registrada em `schema_migrations`.
O servidor inicializa esse historico antes do listener. Consulte ADR-0002.
As chaves de negocio ainda dependem da aprovacao do modelo de dados.

## Limites de confianca e operacao

A rota atual `GET /health` e exclusivamente local e escuta em `127.0.0.1`.
Ela informa disponibilidade do processo e nao atesta conexao com banco,
autenticacao ou prontidao de modulos ainda inexistentes. Rotas de negocio
nao podem ser tratadas como publicas sem politica de autenticacao e autorizacao
aprovada.

O funcionamento operacional local e um requisito. Sincronizacao e integracoes
externas nao podem ser pre-requisitos para vendas ou outras operacoes ainda nao
especificadas.

## Tecnologias

Delphi 13 Athens e VCL; FireDAC e SQLite; Horse somente apos validacao da
versao/licenca e sua incorporacao controlada; React, TypeScript, Vite, Vitest,
PWA e DUnitX; ACBr futuramente para integracoes fiscais e impressao, sujeito a
validacao.

## Cliente desktop na Etapa 2.1

`RhemAliceFood.Desktop.dpr` depende somente das units Desktop e bibliotecas Delphi
de interface/HTTP, sem referencias a FireDAC, SQLite ou infraestrutura do servidor.
O transporte `System.Net.HttpClient` implementa `IHttpTransport` e o contrato
`IHealthClient` verifica exclusivamente o health do adaptador Indy preservado.
Uma thread dedicada consulta a API; somente a thread principal atualiza controles.
Navegacao e preferencias visuais continuam disponiveis com a API desligada.

A area central hospeda frames reutilizaveis, sem MDI. Preferencias locais de estilo
sao arquivos de configuracao do cliente, separados do banco de dados da API.
Consulte [ADR-0003](adr/0003-vcl-desktop-shell.md) e
[relatorio da Etapa 2.1](phase-2.1-report.md).
