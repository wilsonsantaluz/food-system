# Etapa 3.1 — Primeiro incremento funcional: bootstrap e sessões

Data: 2026-11-28. Escopo deste incremento: autenticação local e propriedade da
própria sessão. Gestão RBAC/organização não está concluída por este relatório.

## Implementado

- Bootstrap de uso único pelo console, sem senha padrão ou endpoint público;
  guarda, usuário, perfil inicial e auditoria transacionais.
- Argon2id qualificado, sessões opacas com hash no banco, limites aprovados,
  contagem persistida de tentativas, logout e usuário ativo conferido no servidor.
- Recuperação da conta inicial com confirmação local, redefinição da senha e
  revogação de suas sessões. Não fabrica ator autenticado na auditoria.
- POST /v1/sessions e GET/DELETE /v1/sessions/current; somente a própria identidade.
  Organizações e demais recursos comerciais continuam sem rotas públicas.
- Frame VCL Acesso com campos agrupados, senha mascarada/limpa após envio,
  chamadas assíncronas, estado de erro/offline e token exclusivamente em memória.
  A troca de VCL Style preserva a sessão em memória; reabertura não a restaura.
- Migrações 002 (identidade/estrutura RBAC) e 003 (CNPJ único aprovado, inclusive
  inativos/empresas diferentes). Migração 001 preservada.
- Escritores SQLite com BEGIN IMMEDIATE, LockWait/BusyTimeout e synchronous FULL,
  mais correção da corrida de criação de diretório. Decisão no ADR-0006.

## Validação

Sete projetos Delphi compilados. Suíte core com 47 testes e suíte desktop com
20 testes passaram (67 no total). Inclui fronteiras exatas de expiração,
atividade sem renovar limite absoluto, revogação, usuário inativo, recuperação,
falha de auditoria/rollback e CNPJ duplicado em outra empresa com origem inativa.

`python scripts/test-security-api.py`: oito testes com Indy, ferramenta local
e SQLite reais passaram. Os dois processos de bootstrap tiveram um único
vencedor; o cenário foi repetido após corrigir os conflitos de IO/escrita.
Foram verificados erros genéricos, limitação, hash de token, ausência de segredos
na auditoria e rejeição de Origin/Host/tipo de conteúdo inadequados.

`scripts/test-desktop.ps1 -Security`: bootstrap sintético em diretório temporário,
login/consulta/logout VCL reais, troca de tema, API offline e reabertura passaram.
O diretório de preferências contém somente theme.txt, sem token ou credencial.
Na rodada consolidada, os scripts anteriores API/Desktop passaram, assim como
6 testes Vitest, TypeScript/build Vite, 4 cenários Playwright e 6 verificações do
contrato. O OpenAPI foi validado pelo openapi-spec-validator 0.9.0.
Não houve atualização de npm audit. Logs e capturas estão no diretório desta fatia.

## Capturas e comparação

Capturas reais em `build/evidence/phase-3.1-auth`: `vcl-access-light.png`,
`vcl-session-light.png`, `vcl-session-dark.png`, `vcl-logout-dark.png` e
`vcl-access-offline-dark.png`, além da regressão dashboard/listagem/formulário.
São exclusivamente contas e dados sintéticos criados pelo teste.

Consultados README/índice/tokens e mocks de organização/permissões antes da UI.
Não existe mock de login; o frame adapta superfícies, espaçamento e agrupamento
de campos ao shell nativo. Divergências relevantes: TGroupBox/edits/botões seguem
VCL Styles, sem HTML incorporado; não há matriz RBAC falsa; o banner distingue
autenticação funcional de dashboard demonstrativo. Validação ampla de DPI,
ícones e grids será ampliada junto às telas de gestão, sem alegar sua conclusão.

## Arquivos

- Application: `RhemAliceFood.Application.Security.pas` e contrato de transação.
- Infrastructure: `RhemAliceFood.Infrastructure.Identity.pas`, Schema, Database e Sodium.
- API/composição: ApiServer, Server.dpr e novo AdminTool.dpr.
- Desktop: SessionClient, Access, Main, DPR e registro no runner de testes.
- Testes: Identity.Tests, SessionClient.Tests, Organization.Tests; scripts de
  integração de segurança e opção -Security no smoke VCL; build/CryptoProbe ajustados.
- Contratos/documentação: OpenAPI, verificações, requisitos, regras, modelo,
  segurança, README, ADR-0006, plano da fase 3 e este relatório.

## Limites e próxima fatia

Perfis/permissões/vínculos têm estrutura de dados, mas ainda não possuem CRUD
ou concessões comerciais. Não confundir login com autorização de toda a empresa.
Nenhum endpoint comercial foi exposto por antecipação. Recuperação de outros
usuários por administrador autenticado será entregue com a gestão de usuários.
Retenção de auditoria e homologação de produção permanecem pendentes.

Próxima fatia: RBAC e isolamento efetivos com CRUD protegido de organizações,
usuários, perfis e vínculos, e respectivas telas VCL antes de iniciar o catálogo.
