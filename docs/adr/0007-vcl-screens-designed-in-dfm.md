# ADR-0007: telas VCL desenhadas em .dfm com controles padrão

- **Status:** aceito; substitui parcialmente o ADR-0003 (componentes visuais e paleta).
- **Data:** 2026-11-29
- **Origem:** solicitação explícita do responsável: telas em formulários normais
  para facilitar a manutenção por programadores com pouca experiência.

## Contexto

Até a Etapa 3.1 o shell VCL era montado inteiramente em código: controles criados
com `Create`/`SetBounds`, layout recalculado em `OnResize` e componentes pintados à
mão (`TNavigationButton`, `TIndicatorCard`, `TDemoChart`, `TTableMap`), coloridos por
uma paleta própria (`TUiPalette`). Nada podia ser aberto ou ajustado no designer do
Delphi, e a manutenção exigia conhecer a hierarquia de classes.

## Decisão

- Todo formulário e toda tela têm `.pas` + `.dfm`. Controles, propriedades,
  legendas, hints e eventos ficam no `.dfm`; o `.pas` contém somente os handlers
  e a lógica de apresentação.
- Telas continuam sendo `TFrame` exibidos no `PanelHost` do `TMainForm` (sem MDI),
  criados uma vez no `FormCreate` do formulário principal. Uma unidade por tela,
  sem classe-base de frame nem herança visual.
- Somente controles VCL padrão (`TPanel`, `TLabel`, `TButton`, `TEdit`, `TGroupBox`,
  `TGridPanel`, `TListView`, `TTimer`...). Layout por `Align`, `Anchors`,
  `AlignWithMargins` e `TGridPanel`; não posicionar controles em código.
- O VCL Style ativo colore tudo; a troca de tema em runtime continua via
  `TThemeManager` e não exige repintura manual. `TUiPalette` foi removida.
- Criação de controles em runtime é permitida apenas para itens orientados a dados
  (por exemplo, linhas de uma lista), nunca para a estrutura da tela.
- Textos com acentos nos `.dfm` usam o formato do IDE (`'Descri'#231#227'o'`);
  arquivos `.pas` são UTF-8 com BOM.
- Inalterado: nenhuma regra de negócio ou acesso a banco nas telas; chamadas HTTP
  em threads sem tocar em controles; token somente em memória.

## Consequências

Qualquer programador Delphi abre a tela no designer, altera layout e liga eventos
sem conhecer a infraestrutura. Perde-se o gráfico e o mapa ilustrativos do
dashboard (dados fictícios), que voltam com dados reais nas fatias seguintes.
Os botões do menu ficam com o visual padrão do estilo, sem cores próprias.
Ícones (`TVirtualImageList`) e grids de cadastro serão adicionados no designer nas
próximas telas.
