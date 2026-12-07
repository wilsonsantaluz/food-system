# Roteiro de refatoração: arquitetura modular por feature e Horse → Dext

Estado: **proposta**, aguardando aprovação do proprietário (2026-12-07).
Referência: `delphi-ai-blueprint` (ADR-0005, regras de dependência, ADR da migração Dext).
Método: análise estática do código. Nada foi compilado nem testado para este documento.

## 1. Diagnóstico

### Preservar

- Monólito modular com API única; nenhum cliente acessa o banco.
- Não há SQL fora de `Infrastructure` (busca textual por comandos em literais).
- Regras de domínio separadas em `Domain/Rules`, dinheiro em centavos, UUID, concorrência
  otimista, escopo por empresa/estabelecimento, auditoria.
- 40 suítes `scripts/test-*.py`, além de DUnitX, Vitest e Playwright. As suítes HTTP são a rede
  de segurança da migração.

### Corrigir

| Problema | Evidência |
| --- | --- |
| Organização por camada, não por feature | 15 serviços em `Application/Services` |
| Serviços grandes com várias operações | Orders 2.074 linhas, TableTerminals 1.660, Stock 1.207, FiscalDocuments 1.204 |
| Ciclo entre módulos | `Orders` usa `TableTerminals` na implementation, e o inverso também |
| Aplicação depende de infraestrutura | `Services.Access` usa `Infrastructure.Security.Random` |
| Unidade compartilhada mistura núcleo e catálogo | `Services.Records`: exceções e contexto de acesso junto de imagem de produto e cardápio |
| Acoplamento ao Horse | cerca de 620 ocorrências em 24 arquivos, quase todos em `Api` |
| Desktop sem controllers | nenhuma unit `*Controller*`; 35 arquivos usam `System.JSON`; pasta plana |
| Componentes visuais locais | `RhemAliceFood.UI.*` no lugar do pacote Rhema VCL por tag |
| Composição concentrada | `Bootstrap.DependencyInjection` com 917 linhas |
| Dois estilos de persistência | Trysil mapeado nas entidades de organização, SQL FireDAC no restante |

## 2. Arquitetura-alvo

```text
src/<anel>/<Feature|Core>/RhemAliceFood.<Anel>.<Feature|Core>.<Papel>.pas
anéis: domain, application, infrastructure, api, desktop
```

Features: `Organization`, `Identity`, `Users`, `Roles`, `Audit`, `Customers`, `Catalog`, `Floor`,
`Orders`, `Cash`, `Production`, `Printing`, `Stock`, `Fiscal`, `SelfService` (terminais de mesa),
`PublicPanel`, `Reports`, `Operations` (backup, implantação, notificações).

Regras:

- `Core` é genérico e não cita entidades.
- Um caso de uso por classe/unit, com portas injetadas e `Execute`.
- Cada feature tem seu `Api.<Feature>.Module`; adicionar feature só edita pontos de registro.
- Uma feature não usa outra diretamente. Quem precisa declara uma porta (ex.: `Orders` declara a
  baixa de estoque) e a composição liga o adaptador. Efeitos que não podem travar a venda
  (impressão, NFC-e, e-mail) vão para uma fila gravada na mesma transação.
- Tela desktop: frame `.pas`/`.dfm` + controller + gateway HTTP por feature.

### Limite do escalonamento

O roteiro escala o **código** (módulos independentes). Firebird Embedded continua limitando a um
processo servidor. Para um SaaS futuro: manter `company_id` em todas as tabelas, conexão criada por
fábrica e nenhum estado de sessão só em memória. A troca para Firebird Server fica fora deste
roteiro.

## 3. Fases

Cada fase termina compilada, testada, registrada e integrada antes da próxima. Porte relativo:
P, M, G.

### Fase 0 — Linha de base e rede de segurança (P)

- Resolver o `RhemAliceFoodTablet.dproj` apagado e não commitado; criar branch de refatoração.
- Rodar build, DUnitX e todas as suítes; registrar o que já falha hoje (o CLAUDE.md cita falhas
  em execução paralela de `test-fiscal-api.py` e `test-installer.py`).
- Congelar o contrato HTTP: `docs/openapi.json` conferido contra as rotas reais.
- Trazer `check_architecture.py` do blueprint em modo relatório.
- Escrever os ADRs das decisões da seção 4 e atualizar `AGENTS.md`/`CLAUDE.md`.

**Saída:** linha de base conhecida e violações contadas.

### Fase 1 — Prova técnica do Dext (M)

O blueprint só provou Dext em loopback com Indy. Provar, em projeto descartável, Win32:

- HTTP.sys com **HTTP e HTTPS ao mesmo tempo**, URL ACL e execução como serviço do Windows;
- tempo de parada do serviço (sem drenagem);
- arquivos estáticos com fallback SPA;
- cookies/CSRF, `ETag`/`If-Match`, formato de erro `{"error","request_id"}`;
- upload de imagem e XML grandes;
- carga comparada com o Horse na mesma máquina e no mesmo banco: 10/25/50/100 pollers, e um
  teste longo para memória e handles;
- Linux64, se for requisito: compilar e responder HTTPS com `epoll` + OpenSSL.

**Critério:** nenhum erro até 50 pollers e p95 não pior que o do Horse. **Saída:** decisão de
seguir ou parar, antes de alterar o produto.

#### Avaliação prévia do Dext v1.0.1 (leitura de código, nada executado)

| Item | Hoje com Horse | No Dext | Situação |
| --- | --- | --- | --- |
| HTTPS com certificado no HTTP.sys | instalado e validado (`netsh sslcert`) | `UseHttps`, valida o vínculo do certificado ao iniciar | coberto no código |
| Detectar requisição TLS | leitura de campo privado por RTTI | `IsSecure` nativo | melhor |
| HTTP e HTTPS simultâneos | prefixo extra no mesmo URL group | host próprio com dois servidores (ADR-0027) | provado em HTTP; falta handshake |
| Encerramento | `StopListenGraceful` | sem drenagem | aceito pelo proprietário |
| Concorrência | provider HTTP.sys | HTTP.sys + IOCP, 4 threads por processador, fila e conexões configuráveis | a medir |
| Linux | previsto no ADR-0015, não validado | motor `epoll`; TLS exige `DEXT_ENABLE_SSL` (desligado por padrão) | a provar |

Linha de base de carga (`docs/homologation/performance.md`): 50 pollers sem erros, p95 de 1,6 s
(cardápio) e 2,4 s (painel), sem HTTPS; uma execução com 100 requisições simultâneas teve erros
500 e timeouts. Essa é a marca a igualar, não uma capacidade comprovada.

Linux também depende do produto, não só do servidor HTTP: DPAPI, serviço do Windows, sondas de
implantação, libsodium compilado como DLL Win32, ACBr/certificado e a passagem de Win32 para 64
bits. O desktop VCL continua Windows.

### Fase 2 — Troca do transporte (G)

- Reescrever pipeline, middlewares e controllers em Dext, sem alterar serviços nem contrato.
- Sem fachada de compatibilidade; remover Horse de código, locks, scripts, instalador e docs.
- Fazer em um branch único: os dois servidores não convivem no mesmo processo.

**Saída:** todas as suítes HTTP, o E2E web e o instalador passando sobre Dext.

### Fase 3 — Core e fundações (M)

- Extrair `Core` (erros, contexto de acesso, paginação, unit of work, relógio, aleatório).
- Desfazer `Services.Records`; remover a dependência de `Access` na infraestrutura.
- Criar os módulos por feature e reduzir o `DependencyInjection` ao que é comum.
- Quebrar o ciclo `Orders` ↔ `TableTerminals`.
- Ativar como bloqueantes as regras de direção, Core e ciclos.

### Fase 4 — Fatia de referência: Customers (M)

Migrar uma feature completa (domain → desktop), com casos de uso, repositório, módulo de API,
gateway, controller, tela e testes. Criar o gerador de feature a partir dela.

**Saída:** aprovação do proprietário, incluindo a revisão visual manual.

### Fase 5 — Demais features (G), uma por vez

| Lote | Features | Motivo da ordem |
| --- | --- | --- |
| 5A | Organization, Identity, Users, Roles, Audit | base de todas |
| 5B | Catalog, Floor | cadastros com baixo risco |
| 5C | Stock, Production, Printing | precisam existir como portas antes de Orders |
| 5D | Orders, Cash | núcleo e maior risco |
| 5E | SelfService, PublicPanel, Reports | consomem o núcleo |
| 5F | Fiscal, Operations | integrações externas |

Cada feature entrega: servidor, desktop e testes juntos, e o agregado antigo só diminui.

### Fase 6 — Fechamento (M)

- Todas as regras de arquitetura bloqueantes; nenhum agregado legado.
- Organizar `src/web` pelas mesmas features.
- Baseline de migrações (se aprovado), instalador, atualização e desempenho.
- Só então retomar funcionalidades novas (TEF/Pix, homologação fiscal).

## 4. Decisões do proprietário

| # | Pergunta | Recomendação |
| --- | --- | --- |
| 1 | Refatorar no repositório atual ou recomeçar a partir do blueprint? | No atual: preserva regras, testes e histórico |
| 2 | Consolidar as migrações num esquema inicial único? Isso descarta bancos existentes, inclusive o de demonstração, hoje protegido pelo `CLAUDE.md` | Sim, na Fase 6, com exportação prévia do que importar |
| 3 | Manter o Trysil mapeado? | Não: SQL FireDAC parametrizado, como no ADR-0006 do blueprint |
| 4 | Manter o CRUD genérico por `TResourceRule`? | Substituir por casos de uso tipados, feature a feature |
| 5 | Adotar Rhema VCL por tag no desktop? | Sim, depois de comparar componente a componente na Fase 4 |
| 6 | O app Android FMX continua, ou a PWA o substitui? | Só a PWA, salvo necessidade de recurso nativo |
| 7 | Congelar funcionalidades novas durante as Fases 2 a 5? | Sim |
| 8 | Usar IIS para o React e o certificado? | Não: em Windows 10 o IIS executa 3 (Home) ou 10 (Pro) requisições simultâneas, e o certificado usa o mesmo HTTP.sys. Plano B, se o Dext não atender as duas portas: proxy embutido no instalador (ex.: Caddy), a provar |

SaaS/Linux é **futuro** (decisão do proprietário, 2026-12-07): a Fase 1 prova só Windows. A
proteção de segredos fica atrás de uma porta (DPAPI no Windows hoje), para trocar sem mexer nos
casos de uso.

## Andamento

- 2026-12-07: Dext suspenso por crescimento de memória e handles; Fase 2 não entra. As Fases 3 a 6
  seguem sobre o Horse. Trabalho do Dext no branch `spike/dext-transport`.

- 2026-12-07: branch `refactor/feature-first`; documentação, skills e verificador do blueprint adotados (base da Fase 0). Pendente: build e suítes de linha de base.
- Pendente de definição: substituir o DPAPI (proposta: libsodium com chave em arquivo).

## Resultado da Fase 1 (2026-12-07): seguir

Projeto descartável em `C:\Work\dext-dual-listener-poc\phase1` (`build.cmd`, `run.py`, `soak.py`),
Delphi 13 Win32, loopback, certificado e serviço temporários, removidos ao final.

- Aprovado: HTTP+HTTPS juntos, rota só HTTPS, serviço do Windows (parada em 1,5 s), dois cookies
  `HttpOnly; Secure; SameSite=Strict`, `ETag`/`If-Match` com 412 no formato de erro, upload de
  15 MB, estáticos com fallback SPA próprio, travessia de pasta recusada.
- Carga sem banco (resposta de 5,8 KB com 20 ms de espera), p95 com 100 clientes: Dext padrão
  110 ms, Dext com 64 threads 63 ms, 128 threads 44 ms, Horse 66 ms. Zero erros.
- 120 mil requisições com 64 threads: sem erros, p95 36 ms, memória estável perto de 204 MB
  (Horse: 32 MB em 30 mil).

Pendências para a Fase 2:

- Antes de tudo, compilar e rodar as suítes atuais (linha de base da Fase 0).
- Corpo acima do limite (17 MB) terminou em timeout no cliente, sem 413: garantir resposta 413.
- CSRF é regra da aplicação e não foi provado aqui; portar e testar com a suíte de segurança.
- Medir com Firebird real e FireDAC por requisição; esta prova mediu só o transporte.
- Conferir prefixo e URL ACL na partida (falhas silenciosas do ADR-0027).

- Memória: o Dext usou de 3 a 7 vezes mais que o Horse sob a mesma carga, causa não confirmada.
  Medir por horas com o ritmo real (tablet 15 s, TV 4 s), comparar 16 e 32 threads com 64, e
  investigar se passar de 300 MB.

## Resultado da Fase 2 (2026-12-07): transporte trocado, saída ainda não atingida

Servidor sobre Dext v1.0.1, Horse removido de código, lock, scripts, projetos e docs vigentes.
Compila sem hints ou warnings novos; DUnitX do servidor 154/154; catraca de arquitetura verde.

Linha de base (antes da troca) e estado atual — falhas que já existiam:

- DUnitX do desktop 47/48 (`ShellNavigatesAndCollapses`).
- `test-web-e2e.py`: 17 passam e 16 falham, a mesma lista antes e depois.
- `test-migration-upgrade.py` (checksum de migração divergente) e `test-sample-data.py`.
- `test-server-infra.py`: `test_local_network_access`; `test_concurrent_load_keeps_resources_bounded`
  oscila (também falhou com Horse).

O teste de encerramento passou a se chamar `test_zz_shutdown_under_load_exits_cleanly` e não exige
mais drenagem (ADR-0027); passa.

Verificado em PowerShell elevado: `test-https.py` 7/7, instalador no Windows PowerShell 5.1
(instalação limpa, reparo e atualização) e modo serviço.

Não verificado: instalador no PowerShell 7 (não instalado nesta máquina) e capturas de Desktop.

Pendências:

- Corpo acima de 16 MiB continua sem resposta 413 (o motor do Dext descarta a requisição).
- **Bloqueio: memória e handles crescem no Dext.** Mesma carga (40 rajadas de 1.200 requisições,
  32 clientes): com Horse, handles entre 1.600 e 1.784 e memória em torno de 215 MB, sem tendência;
  com Dext, de 1.833 para 3.257 handles e de 184 para 338 MB, ainda sem estabilizar com clareza.
  Causa não investigada. Decisão do proprietário: preservar o Horse; o Dext não é publicado assim.
  Binário de referência com Horse em `build\horse-baseline` (local, não versionado).
- `RhemAliceFoodTablet.dproj` removido por decisão do proprietário; o README do Android foi ajustado.
- Artefatos de build versionados em `src/delphi/android/Android64/` contrariam o AGENTS.md.

## Fase 3, parte 1 (2026-12-07): API por feature sobre o Horse

Feito, sem mudança de contrato:

- `Api/<Feature>/` com controller e `Module`; `Api/Core` com controller base, contexto de requisição
  e HTTP.sys; `Api.Modules` com o contexto entregue aos módulos.
- `Bootstrap.DependencyInjection` deixou de declarar as factories; cada módulo compõe a sua.

Falta na API: `Api.Common`, `Api.Middlewares` e `Api.Server` seguem na raiz porque conhecem
features (erros e regras de domínio); controllers Backup, Deployment e Notifications ainda usam
infraestrutura direto; não há `Contracts` por feature.

Falta no restante da Fase 3: `Core` de domínio e aplicação, desfazer `Services.Records`, tirar a
dependência de `Access` na infraestrutura e quebrar o ciclo `Orders` <-> `TableTerminals`. Depois,
Fases 4 a 6.

## Fase 3, parte 2 (2026-12-07)

- `Application/Core`: erros, contexto de acesso, unit of work e porta de aleatório.
- Ciclo `Orders` <-> `TableTerminals` quebrado; `Access` não usa mais a infraestrutura.

Decisões do proprietário (seção 4):

- 3: **manter o Trysil**, para não perder o ORM. Fica restrito à infraestrutura.
- 4: substituir o CRUD genérico por casos de uso tipados: sim.
- 5: adotar os componentes Rhema VCL no desktop: sim (são os mesmos).

## Fase 4, lado servidor (2026-12-07): Customers como fatia de referência

- `Domain/Customers` (regras e porta), `Application/Customers` (um caso de uso por unit e portas
  para caixa, escopo e auditoria), `Infrastructure/Customers`, `Api/Customers` (contracts,
  controller, module).
- `Core`: autenticação de sessão, fim de transação com falha e `EStateConflict` (409).

Falta para a saída da fase: desktop (gateway, controller, frame com Rhema VCL) com revisão visual
do proprietário; testes dos casos de uso com fakes; gerador de feature. O cadastro de clientes
ainda usa o CRUD genérico (recursos `customers` e `customer-addresses`).

## Desktop MVC e cadastro de clientes tipado (2026-12-07)

- Desktop: todas as telas VCL seguem view passiva + controller + gateway, com testes de controller
  (84 passam; 1 falha anterior à refatoração, `ShellNavigatesAndCollapses`). Validação visual e no
  designer pendente, com o proprietário.
- Ressalvas: `NetworkForm.Load` e `Printing.Frame.LoadLookups` chamam o gateway sem controller
  próprio; as telas de cadastro em grade ainda leem as linhas JSON na view (`Core.Crud` faz o HTTP).
- Servidor: `customers` e `customer-addresses` saíram do CRUD genérico (casos de uso tipados em
  `Application/Customers`, com testes por fakes). Contrato HTTP mantido.

Falta no servidor: os demais recursos do CRUD genérico (`TResourceCatalog`) e `Services.Records`;
as demais features da Fase 5; `Api.Common`, `Api.Middlewares` e `Api.Server` sem conhecer
features; controllers de Backup, Deployment e Notifications sem usar infraestrutura; gerador de
feature.
