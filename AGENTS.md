# Development instructions

## Regras permanentes

- Preserve Domain, Application, Infrastructure, API, Desktop, web e testes. Clientes acessam exclusivamente a API. Regras de negócio fora das Views e controllers HTTP.
- Delphi 13 Florence Win32; Horse 3 + HTTP.sys (transporte substituível por define), Trysil + FireDAC, Firebird 5 Embedded; React/TypeScript estrito.
- SQL parametrizado, migrações versionadas (não editar publicadas), dinheiro em Int64 centavos. Sem dependência comercial sem aprovação; sem substituir router, ORM, DI ou serializador existentes.
- VCL: PAS + DFM textual editáveis no IDE, TFrame por tela, Align/Anchors, eventos operacionais ligados pelo controller. Reutilizar componentes Rhema; não criar controles custom-painted novos nem montar layouts estáticos em código. Coleções dinâmicas justificadas são permitidas. Preservar DPI e ThemeManager.
- Ícones: scripts/icons.py + scripts/generate-icons.cmd, TVirtualImage conforme ADR-0009. Dados demo somente pelo SampleData/AdminTool sample, nunca em migrações de produção.
- Nunca versionar credenciais, certificados privados, dados de clientes, bancos locais ou builds. Nunca limpar/recriar banco demo. Não simular autenticação ou sucesso em produção.
- Mudanças focadas, erros explícitos, testes proporcionais; não apagar testes, enfraquecer asserções ou mascarar falhas. ADR para mudança de decisão arquitetural.
- Buscar símbolos antes de ler; ler apenas trechos relevantes, não reler arquivos sem necessidade. Não abrir DFMs de 1.000+ linhas para descobrir padrões. Não executar benchmarks ou Full por rotina.

## Roteamento de contexto (ler somente o necessário à tarefa)

| Tarefa | Fonte normativa |
|---|---|
| Comportamento novo | docs/requirements.md + docs/business-rules.md (distinguir aprovado de hipótese) |
| Arquitetura ou módulo novo | docs/architecture.md + docs/architecture/module-development-guide.md + ADR pertinente |
| Retomada de fase | docs/architecture/progress.md; phase-handoff.md ou pwa-phase-handoff.md no mesmo diretório, conforme módulo; sessão nova por fase |
| Persistência/servidor | ADRs pertinentes + docs/deployment.md; plano fase 2 apenas como histórico, confrontado com ADRs vigentes |
| Qualquer validação | docs/standards/validation-policy.md |
| Desktop visual | docs/standards/desktop-visual-validation.md + desktop-design-system.md; consultar catálogo e layout conforme componentes afetados |
| Tela Desktop nova/estrutura | docs/standards/desktop-frame-grammar.md + desktop-component-catalog.md + desktop-layout-rules.md; gerar com scripts/new-screen.ps1 |
| CRUD Desktop | docs/standards/desktop-crud-lifecycle.md |
| Modal Desktop | docs/standards/desktop-modal-rules.md |
| Web visual | docs/standards/web-visual-validation.md + sage-hospitality.md |
| Web operacional (PDV, salão, tablet, KDS, painel, rastreio) | docs/standards/web-operational-design-rules.md + docs/ui-mockups/operational-web.html |
| Referência visual | docs/ui-mockups/README.md e mock/tokens pertinentes; não tratar mock como requisito funcional |

Os caminhos abreviados na tabela são relativos ao diretório do primeiro documento da célula. Normas vigentes e contratos de segurança prevalecem sobre planos antigos. Sage Hospitality prevalece sobre paletas Web anteriores; regras operacionais complementam a identidade vigente. Não alterar DFMs em reformulação exclusivamente Web.

## Gates essenciais

- Desktop: composição Rhema obrigatória, sem controles soltos em TForm; catálogo baseado em fontes reais, não inventar classes/propriedades. CRUD administrativo com grid maximizado e editor embutido oculto; Cancelar/Salvar com sucesso retornam à consulta. Modal só para operação pontual.
- Desktop: lint DFM antes de compilar; build incremental; um lote de captura no fechamento da tela para aprovação humana, nunca captura iterativa. Declarar gate pendente se indisponível.
- Web visual: HMR e inspeção localizada; sem reiniciar API, recriar banco ou compilar Delphi por CSS. Vitest direcionado quando comportamento React mudar.
- Fast direcionado durante desenvolvimento; Regression por impacto compartilhado; Full apenas fechamento autorizado (estado experimental, consultar política). Só processo principal compila Delphi; subagentes não compilam em paralelo.
