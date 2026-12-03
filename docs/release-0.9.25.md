# Release 0.9.25 — diálogos Rhema reutilizáveis

## Substituição dos diálogos VCL

- Novo `TRhemDialog` (unit `RhemAliceFood.UI.Dialog`) substitui `MessageDlg`, `InputQuery` e
  `ShowMessage` no Desktop e nos componentes visuais.
- Modal único, sem barra de título nativa, com card Rhema, ícone semântico, título, mensagem,
  barra de ações e campo de entrada opcional.
- Variantes: informação, sucesso, aviso, erro, pergunta e entrada de texto; suporte a até quatro
  campos (inutilização de NFC-e) e senha/PIN com máscara.
- Ícones semânticos desenhados pela biblioteca central `TRhemIcons`, com cores/soft tokens do
  tema (erro, sucesso, aviso, informação).
- Usado em clientes, usuários/PIN, salão/terminais, cardápios/pedidos, impressão/NFC-e, caixa,
  usuários, parâmetros fiscais, grid e seletor de imagem.

## Validação

- Capturas reais no tema escuro: `build/evidence/desktop-dialog/01-dialogo-confirmacao.png` e
  `02-dialogo-entrada.png`.
- DUnitX: 125/125 e 48/48.
