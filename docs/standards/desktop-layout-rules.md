# Composição e layout Desktop (normativo)

## Consultas
Estrutura lógica: frame-base > cabeçalho da página > card Rhema principal > toolbar de consulta > grid > rodapé/paginação, conforme referências reais. O grid ocupa a área útil restante. Não manter editor permanente ao lado ou abaixo do grid em nenhum CRUD administrativo. O editor abre sob demanda dentro da área de trabalho, conforme desktop-crud-lifecycle.md.

## Formulários
Agrupar campos por finalidade em cards; usar rótulos claros, alinhamento consistente, largura proporcional ao conteúdo e ordem de tabulação lógica. Não empilhar todos os campos em uma coluna por conveniência. Não criar um card para cada campo. Usar seções ou abas apenas quando necessárias.

## Dimensionamento
Reutilizar espaçamentos, alturas, fontes e margens medidos nos DFM aprovados. Usar Align, Anchors, Constraints e margens conforme o padrão existente. Evitar coordenadas absolutas frágeis, sobreposição e espaços mortos. Preservar comportamento High DPI; permitir rolagem da área de conteúdo quando necessário, mantendo ações acessíveis.

## Barras de ações
Botões nunca ficam soltos sobre o conteúdo. Toda ação de rodapé ou de formulário pertence a um contêiner `TRhemCard` (por exemplo, `Variant = cvSubtle`) com `Align = alBottom`, `AlignWithMargins = True`, margem superior de separação e `Padding` interno. Barras inline (endereços, itens auxiliares) usam o mesmo contêiner; não usar `cvTransparent` sem superfície para agrupar ações. O rodapé reserva espaço e não encobre campos, grids nem mensagens.

Os pares Salvar/Cancelar mantêm separação horizontal mínima de 12 pixels lógicos
(96 DPI), definida no DFM por `AlignWithMargins` e pela margem do botão voltada
ao outro botão. A escala do VCL ajusta essa distância ao DPI do Windows; não
compensar o espaçamento com posições fixas em Pascal.
Cancelar usa `Kind = bkSecondary` para delimitar sua área com contorno, inclusive
sem hover. A habilitação de Salvar/Cancelar segue o RF-10 e o ciclo de vida dos CRUDs.

## Espaçamento (critério de aceite)
A VCL não tem folha de estilo: todo componente visual precisa de respiro explícito. Uma tela só é
aceita quando, em 96 DPI:
- conteúdo de um card com superfície fica a 12 px ou mais das bordas (padrão 16);
- blocos vizinhos (abas, indicadores, filtros, grid, rodapé) têm 16 px entre si, 8 px no mínimo;
- nenhum ícone, texto ou controle encosta em borda ou em outro bloco.

O `TRhemCard` já impõe o respiro dos indicadores (`tsMetric`) e da linha que os contém, além de
cor, sombra, borda e destaque no hover. Não duplicar isso no DFM. O lint (`check-dfm.ps1`, R7)
reprova card com `Padding` lateral abaixo de 12.

## Estados

Carregamento, lista vazia, falha de rede, validação e falta de permissão devem ter apresentação coerente. Não substituir a tela inteira por MessageBox para erros recuperáveis. A política de mensagens deve seguir o componente de diálogo existente.

## Restrições
Não criar uma segunda biblioteca visual, não alterar componentes globais para acomodar uma tela, não substituir controles Rhema por controles genéricos apenas para facilitar implementação. Se um componente não atender ao requisito, documentar a lacuna antes de propor extensão reutilizável.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.
