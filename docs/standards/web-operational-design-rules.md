# RhemAlice Food — regras de interface operacional web

Proposta de referência solicitada para evolução Web; não altera VCL nem declara homologação. Complementa docs/design-system.md e docs/standards/sage-hospitality.md. O mockup antigo ../ui-mockups/operational-web.html é histórico e não representa mais a identidade aprovada.

## Identidade e tokens
Identidade Sage Hospitality (2026-12-04): verde profundo #1E4A3B, verde sálvia #8FA68C, champagne #BFA26A, marfim #F6F2E9, superfície #FFFDF7, texto #20302A, secundário #5A6A60, borda #DED6C5. Tema escuro: fundo #101915, superfície #17231D, primário #9DBFA6, texto #F2EFE7. Vermelho #B3413A apenas em estados semânticos (cancelado, erro, perigo). Semântica operacional mantém contraste AA no claro e no escuro. Não usar cor isoladamente para estado; texto e ícone obrigatórios. Marca configurável por estabelecimento se já suportada.
Usar tokens CSS existentes e data-theme, sem duplicar ThemeProvider. Fonte system-ui local e serifa institucional local (Georgia) em títulos; espaçamento base 8, raio 12/20px, bordas discretas, sombras suaves. Botões e campos operacionais >=48px, foco visível, WCAG 2.2 AA (4.5:1 texto normal, 3:1 texto grande e controles). Validar contraste real. Sem fontes/CDN externos.
Fotos reais do catálogo, proporção 4:3, object-fit cover, sem filtros artificiais; fallback local. A cor da identidade não substitui evidência de apetite; valorizar a foto pelo enquadramento e pela hierarquia.

## Composição
Cabeçalho compacto 64px com módulo, estabelecimento, operador quando aplicável, conexão e tema. Sem menu administrativo. Layout responsivo: 390, 768, 1024, 1440 e 1920px. Sem overflow horizontal de página. Reutilizar AppShell, ProductTile, TableTile, OrderSummary e demais componentes quando compatíveis. Não impor nova biblioteca.
PDV: catálogo pesquisável e categorias à esquerda, comanda fixa à direita (~360px), total e receber destacados; em celular alternar catálogo/comanda com resumo persistente. Atalhos documentados, foco de busca, pagamento com confirmação e proteção contra duplo envio. Não expor cadastros.
Salão: cards de mesas com número, ocupação, tempo e pendências; detalhe com itens e entrega parcial; filtros por ambiente e status; ações de garçom acessíveis em celular.
Tablet: fotos grandes, categorias, complementos, carrinho persistente e consumo; confirmar pedido explicitamente; preservar pareamento e sessão atuais.
KDS: cards por pedido e estação, colunas aguardando/em preparo/pronto, tempo decorrido, quantidades, observações e ações por item; no celular alternar colunas por filtro. Atraso com texto e ícone; limites configuráveis. Sem valores financeiros.
Painel público: tela cheia, duas colunas preparação/prontos, números grandes (clamp 32–96px), alto contraste, sem nomes, mesas privadas ou valores. Escopo de leitura por estabelecimento. Não usar vermelho para todos os estados.
Rastreio: timeline com horário do servidor, ator autorizado, item, transição e motivo; distinguir produção, atendimento e pagamento. Não inventar estados incompatíveis com domínio.

## Comportamento
Estados carregando/vazio/erro/desconectado explícitos; manter última leitura sinalizada como desatualizada; não confirmar escrita sem resposta persistida. Reconectar e recarregar snapshot. Operações críticas com confirmação, foco restaurado e prevenção de duplicidade. Permissões no servidor, isolamento empresa/estabelecimento. Sem credenciais em mockups. Sem dados pessoais reais.
## Gate
Comparar capturas Playwright claro/escuro em 390/768/1440 e painel 1920; verificar teclado, foco, toque, contraste, estados vazios/erro/desconexão e ausência de overflow. Vitest e build; testes API/DUnitX quando domínio mudar. Registrar desvios. Mockups são dados fictícios e não implementam negócio. Não alterar desktop, publicar release ou migrar banco nesta etapa de design.

## Identidade Web vigente — Sage Hospitality
A referência aprovada em `docs/standards/sage-hospitality.md` e `docs/ui-mockups/sage-login.html` prevalece sobre paletas, mockups e gates visuais Web anteriores. Não modificar DFMs nesta reformulação. Validação visual manual pelo proprietário; não executar automação visual ou regressão completa para esta tarefa.
