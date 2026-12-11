# Fase 2 — ajustes pós-validação visual

Base funcional da fase 1 aprovada; esta fase corrige a qualidade visual sem reescrever a arquitetura.

## Causas investigadas
| Problema | Causa | Correção |
| --- | --- | --- |
| Categoria "Lanches" duplicada | Duas cargas iniciais criam a categoria: o seed de `Schema.pas` (deduplica por nome) e a migração `003_sample_menu_options` de `SampleData.pas` (id fixo, deduplica só por id). A empresa de demonstração fica com duas. Migração publicada não se edita. | A interface diferencia nomes repetidos com a ordem (`Lanches (ordem 7)`, `uniqueLabels`). **Nenhum registro foi alterado**; unificar é decisão do proprietário (mover produtos e excluir uma das categorias em Configurações). |
| Modalidade de preço "invisível" | Regra global `button[aria-pressed="true"]` em `styles.css` sobrescrevia o fundo do botão primário selecionado (texto claro sobre fundo claro). | Seletor próprio com `role="radio"`/`aria-checked`, bordas e cores explícitas. |
| Preços sem duas casas | `formatCentsInput` aparava zeros (`28,9`, `50`). | Sempre duas casas (`28,90`); teste atualizado. |
| Preço único x por tamanho | Ao passar a tamanhos o preço único (sem tamanho) continuava vigente; ao voltar, o preço dos tamanhos ficava órfão. | Ao salvar, o preço do modelo abandonado é **encerrado** (`valid_until`), nunca apagado: histórico preservado. |
| Miniaturas / ordenação | Só existia imagem por produto na API; `position` existe em `menu-items`. | `ProductThumb` (uma consulta por item visível, em cache 5 min) e subir/descer gravando `position` 1..n. |

## Decisões
- **Tamanhos nunca são excluídos ao sair da modalidade:** o servidor recusa excluir tamanho com preço (409). O editor **desativa** o tamanho e **encerra** o preço (`valid_until`), preservando o histórico.
- **Não publica incompleto:** cardápio marcado exige preço no canal dele (regra em `stepProblem`, etapa Publicação); vale também para o cardápio pré-selecionado no Menu Builder.
- **Editor em 4 etapas:** Dados do produto (inclui descrição comercial e imagem) · Preços e tamanhos · Personalização · Publicação. Prévia permanente à direita (empilha abaixo de `md`). Estados da etapa: ativa, válida, com erro, pendente.
- **Imagem antes da primeira gravação:** fica no rascunho e é enviada depois que o produto é criado (a API exige o id). Falha no envio é relatada como falha parcial.
- **Ficha técnica:** atalho "Ficha técnica no Estoque" (nova aba, com `stock.read`); o editor da ficha não é duplicado.
- **Cadastros contextuais:** `ResourceEditorDialog` (extraído do `ResourcePage`) cria/edita categoria e unidade a partir do editor e seleciona o registro salvo sem perder o rascunho. Perguntas usam o `QuestionDrawer`, que também é a manutenção centralizada em Configurações.
- **Configurações:** navegação vertical agrupada (Cadastros básicos, Personalização, Operação, Recursos). `?aba=opcoes` aponta para Perguntas e opções. Rotas antigas continuam roteadas.
- **Landing:** indicadores calculados dos cadastros reais (produtos ativos, cardápios, sem preço vigente, fora dos cardápios, indisponíveis na filial, perguntas sem opções), cada um com link. Nenhum dado inventado.
- **Menu Builder:** miniatura/placeholder, ordenação, chips de variantes/perguntas/complementos pagos, "Adicionar em <categoria>", criar produto já com categoria e cardápio, "Desvincular" com ícone, texto e descrição.

## Critérios de aceite
- [ ] Categoria duplicada distinguível nos seletores e no Menu Builder; nenhum registro excluído.
- [ ] Modalidade de preço selecionada claramente visível nos dois temas.
- [ ] Valores monetários com duas casas em campos, prévia e listas.
- [ ] Trocar preço único ↔ tamanhos não deixa preço vigente conflitante; histórico mantido.
- [ ] Editor com 4 etapas, prévia lateral, estados das etapas e salvar direto na edição.
- [ ] Imagem escolhida antes de gravar é enviada após a criação.
- [ ] Criar categoria/unidade/pergunta a partir do editor seleciona o registro e mantém o rascunho.
- [ ] Menu Builder com miniaturas, ordenação persistida, criação contextual e desvincular claro.
- [ ] Configurações com navegação vertical agrupada; rotas antigas funcionando.
- [ ] Landing com indicadores reais e cards de navegação menores.
- [ ] Typecheck, build e testes focados passando. Validação visual: manual do proprietário.

## Limitações conhecidas
- A ordenação grava `position` item a item (a API não tem operação em lote); numa falha no meio, parte da ordem pode ter mudado e é relida ao recarregar.
- Miniaturas fazem uma consulta de imagens por item exibido.
- "Indisponíveis" depende de `availability.read` e conta só as linhas com `available = false` nesta filial.

## Validação contra o servidor real (banco de testes instalado)
Fluxo executado no Chrome (Playwright) contra `http://127.0.0.1:8090`, com conferência independente pela API:
criar produto com imagem escolhida antes de gravar, categoria criada de dentro do editor (selecionada sem perder o rascunho), 2 tamanhos x 2 canais, pergunta existente + pergunta nova no Drawer (com opções), publicação, edição com troca tamanhos ↔ preço único, Menu Builder (disponibilidade, subir/descer com `position`, desvincular e readicionar, criar produto com contexto) e todas as seções de Configurações.

Defeitos encontrados e corrigidos nesta validação:
- Drawer de pergunta abria **atrás** do modal do produto (z-index): agora acima dos modais.
- Voltar a preço único tentava **excluir** tamanhos com preço (409) e deixava preço único junto com tamanhos: agora desativa o tamanho e encerra o preço.
- Cardápio pré-selecionado no Menu Builder permitia publicar produto **sem preço**: agora bloqueia com mensagem.
- Switch de disponibilidade sem nome acessível (`inputProps` não é mais aplicado no MUI 7): agora `slotProps.input`.

Observação de dados (não alterada): o banco de demonstração tem categorias "Lanches" e perguntas ("Ponto da carne", "Como deseja o preparo?", "Deseja adicionais?") duplicadas por cargas iniciais diferentes; a interface as distingue, a unificação é decisão do proprietário.

## Prévia do cardápio igual ao tablet

A prévia do Menu Builder reutiliza o `MenuView` do tablet (categorias laterais, busca, cartões com foto,
composição, preço e "A partir de"), alimentado por `MenuPreview.tsx` com os dados do Builder. Fotos reais
(URLs locais, revogadas ao fechar). Como no cardápio real, itens sem preço no canal ou indisponíveis não
aparecem (o diálogo informa quantos ficaram de fora). Categorias usam o nome real e são agrupadas por
nome, como no tablet. `MenuView` ganhou a propriedade opcional `stickyOffset` (padrão: altura do cabeçalho
do tablet). `ProductCard` e seu teste foram removidos por ficarem sem uso.
