# Release 0.9.23 — Glow.vsf alinhado aos tokens Rhema

## Correção

- `styles/Glow.vsf` versionado com fontes e cores do produto: Segoe UI 9, texto #F3F4F6,
  face #1F2937, menu/hover/bordas/destaques dos tokens escuros Rhema.
- `build-delphi.cmd` sobrescreve o `Glow.vsf` do Redist pelo arquivo versionado em `styles/`,
  mantendo a correção em toda compilação e no pacote de instalação.
- `StyleSource` normaliza também o estilo de fonte, a cor do objeto raiz dos menus e o texto
  dos itens (normal/ativo/desabilitado), eliminando a face padrão e a fonte fina do VSF original.
- Verificação do arquivo gerado: `menu=Segoe UI 9 style=0`, `popup=Segoe UI 9`,
  `bg=#1F2937`, `btnface=#1F2937`, `text=#F3F4F6`.

## Validação

- Captura única do menu de contexto do grid com o tema Glow customizado:
  `build/evidence/desktop-style/01-menu-glow.png`.
- Compilação Delphi concluída.
