# Release 0.9.24 — menu em negrito no padrão do cabeçalho do grid

## Ajuste visual

- Fonte dos menus (barra e popup) definida em Segoe UI 9 **negrito**, igual ao cabeçalho do
  `TRhemDataGrid`, com os estados normal, selecionado, hot e desabilitado.
- Texto dos itens de menu e objeto raiz dos menus também em negrito; ícones ficam mais legíveis
  sobre a face escura `#1F2937`.
- `Screen.MenuFont` passa a usar o mesmo peso do cabeçalho do grid.
- `styles/Glow.vsf` regenerado: `menu=Segoe UI 9 style=1`, `popup=Segoe UI 9`,
  `btnface=#1F2937`, texto `#F3F4F6`.

## Validação

- Compilação Delphi concluída.
- DUnitX Desktop executado a partir do build isolado.
