# RhemAlice Food — regras de interface operacional web

Proposta de referência solicitada para evolução Web; não altera VCL nem declara homologação. Complementa docs/design-system.md. Consultar o mockup ../ui-mockups/operational-web.html antes de implementar.

## Identidade e tokens
Tema claro padrão: brand #B91C1C, hover #991B1B, background #FAF7F2, surface #FFFFFF, text #292524, muted #57534E, border #E7E5E4. Tema escuro: background #171412, surface #292524, text #FAFAF9, muted #D6D3D1, brand #F87171 (texto escuro sobre botão). Semântica: aguardando #64748B, preparação #B45309, pronto #15803D, entregue #1D4ED8, cancelado #BE123C, fechamento #7C3AED. No escuro usar variantes claras com contraste verificado. Não usar cor isoladamente para estado; texto e ícone obrigatórios. Marca configurável por estabelecimento se já suportada.
Usar tokens CSS existentes e data-theme, sem duplicar ThemeProvider. Fonte system-ui local, escala 14/16/20/24/32, espaçamento 4/8/12/16/24/32, raio 12px, bordas discretas. Botões e campos operacionais >=48px, foco visível, WCAG 2.2 AA (4.5:1 texto normal, 3:1 texto grande e controles). Validar contraste real. Sem fontes/CDN externos.
Fotos reais do catálogo, proporção 4:3, object-fit cover, sem filtros artificiais; fallback local. Não prometer aumento de apetite por cor. Estudos: https://doi.org/10.1186/s13411-015-0031-3 ; https://doi.org/10.3389/fpsyg.2020.589826 ; https://pubmed.ncbi.nlm.nih.gov/34918537/ . Evidência contextual e inconsistente; vermelho é escolha de identidade.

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
