# Instruções canônicas — RhemAlice-Food

## Invariantes

- Delphi 13 Florence, Win32. Domain/Application sem VCL, Dext, Trysil, FireDAC ou tipos de SO.
- Domain -> Application; Infrastructure implementa as portas; API e VCL adaptam; Bootstrap compõe.
- Clientes usam só a API. Cada requisição tem seu contexto de persistência; nunca compartilhar
  conexão FireDAC entre threads. Repositórios não fazem commit; o caso de uso define a transação.
- Dinheiro em Int64 centavos, UUID externo, concorrência otimista, escopo empresa/estabelecimento.
  Migrações publicadas não são editadas. Não recriar o banco de demonstração.
- HTTP é Horse sobre HTTP.sys (ADR-0015). O Dext (ADR-0027) está suspenso; não introduzir.
- Contextos de negócio (ADR-0028): Dashboard, Sales, Catalog, Floor, Stock, People, Financial,
  Fiscal, Administration; Printing e PublicPanel à parte. Coesão funcional define a divisão: sem
  controller/service/use case/factory obrigatório por entidade ou operação, sem unit por CRUD.
  Infraestrutura compartilhada (TAppDbContext, repositório genérico Trysil, serialização em
  Api.Core.Json, Bootstrap.Services). Referência completa: contexto People.
- Tela: frame `.pas`/`.dfm` + controller + gateway; sem HTTP, JSON ou regra na view.
- Não adicionar dependência comercial sem aprovação. Não versionar credenciais, bancos ou builds.

## Evidência

- Alteração Delphi só está pronta depois de compilada (`scripts\build-delphi.cmd`), sem erros,
  hints ou warnings novos no código do repositório. O que não rodou é relatado como não verificado.
- Rodar `python scripts/check_architecture.py` em mudanças estruturais.
- Validar por impacto: docs/standards/validation-profiles.md.
- Não controlar a GUI nem capturar telas sem autorização explícita.

## Economia

Buscar antes de abrir; ler trechos; ler só o documento da tarefa.

## Roteamento

| Tarefa | Ler |
| --- | --- |
| Onde fica / dependência | skill `delphi-architecture`; docs/architecture/DEPENDENCY-RULES.md |
| Novo módulo / migrar contexto | docs/adr/0028-business-contexts.md; contexto People como modelo |
| Tela VCL | skill `delphi-vcl-mvc`; docs/standards/desktop-*.md |
| Testes / revisão | skills `delphi-testing`, `delphi-code-review` |
| Regras de negócio | docs/requirements.md, docs/business-rules.md |
| Web | docs/standards/web-*.md, docs/standards/sage-hospitality.md |
| Continuar a refatoração | docs/architecture/CONTINUATION.md |
| Módulo financeiro | docs/financial-roadmap.md |
| Tablet, comandas por mesa, chamados de mesa, cardápio digital | docs/tablet-comandas.md |
| Chamados / suporte / ticket / aviso Telegram | docs/support-desk.md; agente `support-ticket-resolver` |

## Current implementation phase and UI conventions

- For phase 2, read `docs/phase-2-implementation.md` before changing persistence, HTTP adapters, desktop appearance, or web UI.
- Implement themeable UI: central theme selection for VCL Styles (only installed styles), CSS design tokens with light/dark variants for React, and semantic component styling independent of business rules.
- Treat color tokens, UI mockups, and business modules in the phase-2 plan as provisional until validated; do not claim operational functionality from static demonstrations.

## Visual reference library
Before implementing or changing UI, consult `docs/ui-mockups/README.md`, `index.html`, the relevant HTML mock and `design-tokens.css`. Preserve existing VCL Styles and React architecture. Mockups are illustrative, not executable business requirements. Compare actual screenshots in both themes and document deviations; phase-3 implementation and security contracts take precedence.

## Delphi visual designer convention
Use paired `.pas` and text `.dfm` resources (`{$R *.dfm}`) for static VCL forms and frames, including login, setup, shell and CRUD screens. Keep controls, layout, anchors, alignment, tab order editable in the IDE designer. Bind operational events in the screen controller; keep Views presentation-only and business logic in application services. Dynamic controls are permitted for data-driven collections (tables, products, charts) with documented justification. Preserve ThemeManager and DPI support; avoid constructor-built static layouts. Consult `docs/ui-mockups/login.html` for login; no hardcoded credentials or simulated authentication in production. Validate opening forms in the IDE when possible and report limitations.

## Guardrails visuais obrigatórios — Desktop Rhema

Para qualquer alteração de interface Desktop, ler e cumprir:

- `docs/standards/desktop-design-system.md`
- `docs/standards/desktop-layout-rules.md`
- `docs/standards/desktop-modal-rules.md`
- `docs/standards/desktop-visual-validation.md`
- `docs/standards/desktop-component-catalog.md`

Aplicar também as normas de arquitetura MVC e Delphi moderno existentes. Antes de editar, identificar frame-base, cards Rhema, DFM de referência e tokens reais. Toda tela, inclusive modal, deve manter a composição Rhema. Proibido entregar controles soltos em TForm. Não inventar componentes nem copiar telas visualmente inadequadas. Compilar e executar o gate visual; se não for possível, declarar pendência. Estas regras prevalecem sobre convenções anteriores de UI incompatíveis. O catálogo deve ser preenchido com evidências do código antes de criar novas telas.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.

## Guardrails Web operacionais
Antes de alterar PDV, salão, tablet, KDS, painel ou rastreio, ler `docs/standards/web-operational-design-rules.md` e abrir `docs/ui-mockups/operational-web.html`. Aplicar os tokens e gate visual ali definidos; preservar contratos e VCL. A referência operacional prevalece sobre a paleta web provisória anterior, sem alterar regras de negócio.

## Identidade Web vigente — Sage Hospitality
A referência aprovada em `docs/standards/sage-hospitality.md` e `docs/ui-mockups/sage-login.html` prevalece sobre paletas, mockups e gates visuais Web anteriores. Não modificar DFMs nesta reformulação. Validação visual manual pelo proprietário; não executar regressão completa para esta tarefa. A inspeção localizada de `docs/standards/web-visual-validation.md` não é regressão e pode ser usada quando pedida.
