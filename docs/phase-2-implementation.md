# Etapa 2 — Persistência, infraestrutura e identidade visual

> Plano de implementação para Codex/Copilot. Preservar o código e as decisões existentes. **Não** presumir regras comerciais aprovadas. Consultar `AGENTS.md`, `docs/requirements.md`, `docs/business-rules.md` e `docs/architecture.md` antes de alterar código.

## Situação da fundação
- Delphi 13 Athens; API mínima Indy e `GET /health`; Horse **não instalado** e **não é pré-requisito** desta etapa.
- React/TypeScript/Vite + Vitest; código mínimo compilável.
- Resultados informados pelo desenvolvedor: 2 testes DUnitX, 1 teste Vitest e builds concluídos. Não tomar isso como substituto de novos testes.

## Progresso implementado em 2026-11-28

- [x] Configuracao por ambiente e caminho absoluto fora do executavel por padrao.
- [x] SQLite/FireDAC estatico, conexao por unidade de trabalho e contrato Application.
- [x] Historico de migracoes com SHA-256, ordem, repeticao, upgrade e rollback.
  Scripts sao listas SQL incorporadas em registros numerados; ADR-0002 documenta
  essa escolha em lugar de arquivos SQL externos. Nenhuma tabela comercial criada.
- [x] Bootstrap na inicializacao; falhas impedem abertura do listener.
- [x] Indy preservado em loopback, erros JSON e request ID; teste de integracao real.
- [x] Proposta de seguranca em `security-proposal.md`, explicitamente nao aprovada.
- [x] Tokens light/dark, preferencia local, shell React e componentes demonstrativos.
- [x] Documentacao de uso e inventario dos arquivos VCL Styles instalados.
- [x] Shell VCL e ThemeManager entregues na Etapa 2.1, com paginas TFrame e cliente HTTP.
- [x] React validado em Chrome real, incluindo temas, desktop, tablet e celular.
- [ ] Validacao completa com leitores de tela, dispositivos fisicos e usuarios.
- [ ] Aprovacao de identidade, regras comerciais e contratos de seguranca.

Evidencias desta entrega: `scripts\test-delphi.cmd` compila servidor/testes;
12 testes DUnitX (2 de dominio e 10 de persistencia). `scripts\test-api.ps1`
valida health, 404/405, JSON, IDs e criacao do banco. No web, `npm test`:
6 testes; `npm run build`: TypeScript estrito e Vite. Consultar o resumo da
execucao para confirmar os resultados reais; estes numeros nao substituem reexecucao.

Pendencias de negocio: vinculos empresa/filial/usuario, isolamento, perfis,
sessoes, cadastros, estados e numeracao de pedidos, precos, impostos, estoque,
pagamentos, caixa, cancelamentos, sincronizacao e auditoria/retencao. Sem aprovacao,
nao criar repositorios comerciais, autenticacao funcional ou endpoints operacionais.

Atualizacao da Etapa 2.1: consultar `phase-2.1-report.md` para arquivos, capturas,
28 testes Delphi, 6 Vitest, 4 testes de navegador e integracoes reais executadas.
Decisoes do shell/tema/HTTP estao no ADR-0003. O planejamento da Etapa 3 esta
em `phase-3-planning.md`; implementacao dos cadastros depende das validacoes ali registradas.

Proximos incrementos: validar prototipo com usuarios, acessibilidade e demais
ambientes; aprovar contratos de seguranca e o primeiro dominio cadastral.

## Escopo desta entrega (incremental)
1. **Persistência SQLite/FireDAC**: configurar caminho de banco (sem segredos hardcoded), conexão por unidade de trabalho e repositórios desacoplados; inicializar em diretório de dados apropriado, não na pasta de executáveis.
2. **Migrações**: scripts numerados, tabela de controle, checksum, aplicação segura e idempotente, testes de banco novo, repetição de migrações e atualização. Evitar inventar tabelas comerciais definitivas; começar por infraestrutura e entidades aprovadas, ou usar fixtures de teste.
3. **Segurança**: escrever proposta de autenticação/autorização, sessões, armazenamento de senhas (hash moderno), perfis, auditoria e isolamento entre filiais; só implementar endpoints de negócio após aprovação dos contratos e regras. Não expor o servidor Indy em 0.0.0.0 sem TLS, controle de acesso e modelo de ameaça.
4. **Infraestrutura da API**: manter Indy por enquanto, isolar o adaptador HTTP para troca eventual por Horse sem alterar Domain/Application. Adicionar rastreamento de erros, responses padronizadas, configuração e testes de integração.
5. **Design system**: construir tokens e componentes-base para React e um ThemeManager para VCL. Criar **somente protótipos/dados fictícios explicitamente marcados**, sem simular operações persistidas ou declarar fluxos concluídos.
6. **Teste**: executar build Delphi, DUnitX, npm test e npm run build; registrar comandos/resultados. Se algo não executar, informar, sem assumir sucesso.

## Visual solicitado: moderno, administrativo e operacional
Referência conceitual: painel com menu lateral, cabeçalho discreto, cards, tabelas limpas, estados semânticos; tablet com mesas em grade e botões de produto grandes. **Não copiar a identidade do Consumer.** Design visual inspirado no protótipo de atendimento já discutido.

### Tokens de referência (provisórios; não são marca aprovada)
| Papel | Light | Dark |
|---|---|---|
| background | `#F5F7FA` | `#111827` |
| surface | `#FFFFFF` | `#1F2937` |
| surface-secondary | `#EDF2F5` | `#293548` |
| text | `#172337` | `#F3F4F6` |
| text-secondary | `#64748B` | `#A7B2C4` |
| primary | `#0F766E` | `#2DD4BF` |
| success | `#218451` | `#4ADE80` |
| warning | `#B86B12` | `#FBBF24` |
| danger | `#C43D45` | `#FB7185` |
| border | `#DCE3EA` | `#3B475A` |

- Tipografia: Segoe UI no Windows; React com fonte system-ui. Escala e contraste acessíveis; nunca depender apenas de cor para o estado.
- Layout desktop: sidebar com largura ~220–256 px, topbar 56–64 px, conteúdo com grid fluido, cards com raio 10–12 px, tabelas com filtro e estados vazios.
- Tablet: alvos de toque com ao menos ~44–48 CSS px; cartões de mesas e produtos responsivos; ações críticas com confirmação.
- Componentes React: AppShell, Sidebar, Topbar, PageHeader, StatCard, StatusBadge, DataTable, EmptyState, ConfirmDialog, TableTile, ProductTile, OrderSummary.
- VCL: centralizar estilo em `ThemeManager`; usar VCL Styles oficiais instalados, sem embutir identidade visual em formulários; permitir seleção de estilo instalado em runtime e persistir preferência por usuário ou terminal. Fazer fallback para estilo nativo se ausente. Avaliar compatibilidade de estilos em componentes e diálogos antes de escolher defaults.
- **Importante**: tema não é arquitetura. Separar tokens, semântica, layouts e componentes do mecanismo VCL Styles. Não criar um tema `.vsf` do zero agora; inventariar estilos disponíveis no Delphi 13 e adotar como padrão provisório um estilo claro e um escuro efetivamente presentes. Não assumir nome de estilo não instalado.
- React: CSS variables para cores/spacing e atributo `data-theme`; persistir preferência local e permitir alternância. Garantir que temas web e VCL compartilhem linguagem visual, sem depender da mesma implementação.

## Entregáveis
- `docs/phase-2-implementation.md`: plano, dependências, decisões e riscos.
- `docs/design-system.md`: atualizar conforme este guia, marcando tokens como provisórios.
- `docs/adr/`: ADR para decisões estruturais novas.
- Infraestrutura de persistência/migrações e testes mínimos executáveis.
- `ThemeManager` no desktop quando existir shell VCL compilável; não fabricar telas de negócio para forçar criação de form.
- Componentes React visuais de demonstração (sem endpoints fictícios de negócio), com testes.
- Lista explícita de requisitos bloqueados por validação de negócio.

## Critérios de aceite
- Execução sem internet das partes locais já implementadas.
- Migrações repetíveis com checksum e rollback em caso de falha suportada.
- Nenhum dado comercial em banco ou UI é tratado como regra aprovada.
- Nenhuma query FireDAC em forms; nenhuma conexão SQLite no React.
- Alternância entre light/dark no React, e seleção de VCL Style disponível quando o desktop existir.
- Builds/tests anteriores preservados; testes novos para persistência, tema e regressões.
- README descreve como executar e ajustar temas; evidências reais de compilação e testes no resumo final.

## Solicitação ao agente
Implemente a Etapa 2 em pequenos incrementos, começando pela persistência/migrações e configuração; depois prepare o design system e os componentes de interface. Preserve Indy até uma decisão explícita sobre Horse. Antes de modelar cadastros, pedidos, preços, impostos ou autenticação funcional, identifique as regras ainda não aprovadas e registre pontos de decisão. Não introduza dependências pagas. Ao terminar, informe arquivos modificados, testes realmente executados, decisões pendentes e próximos passos.
