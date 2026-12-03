# Gate de validação visual Desktop (normativo)

Uma tela que compila não está automaticamente concluída.

## Antes da implementação
Registrar referência aprovada (caminho PAS/DFM e screenshot, quando existir), componentes Rhema reutilizados e estrutura de composição. Se não houver referência suficiente, não inventar um padrão: apresentar proposta para aprovação.

## Depois da implementação
- Compilar com Delphi 13 Florence usando scripts existentes.
- Abrir a consulta e edição embutida reais, e o modal operacional quando aplicável, não apenas um mock HTML.
- Capturar tema claro e escuro; validar em resolução de referência e resolução reduzida, além de escala Windows 100% e 150% quando disponível.
- Inspecionar visualmente as capturas: cards, cantos, fontes, margens, alinhamento, foco, contraste, ícones, recortes, rolagem e rodapé.
- Validar estados vazio, carregando, erro e preenchido quando aplicáveis.
- Validar abertura/fechamento repetidos, navegação por teclado e resposta de API com erro.
- Comparar com a referência aprovada. Corrigir divergências antes de declarar conclusão.

## Evidência
Registrar caminho das capturas reais, referência utilizada, build, testes direcionados e divergências remanescentes. Reutilizar scripts de captura existentes. Não gerar imagens fictícias como evidência. Se ambiente gráfico, DPI ou execução não estiver disponível, declarar o gate pendente; não afirmar homologação visual.

## Escopo e custo
Não executar regressão completa, refatoração global ou publicação por causa de uma alteração visual isolada, salvo autorização. Não publicar tela que falhou no gate.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.
