# ADR-0009: shell ERP do administrativo, tela de acesso e ícones

- **Status:** aceito; complementa o ADR-0007 (telas em .dfm).
- **Data:** 2026-11-29
- **Origem:** pedido do responsável (modelos de login e de dashboard ERP SaaS).

## Decisão

- **Tela de acesso** (`TLoginForm`, .dfm) antes do formulário principal; após autenticar
  o dashboard abre automaticamente. "Sair" revoga a sessão e volta à tela de acesso.
  Token somente em memória. A página antiga "Acesso" foi removida.
- **Formulário principal**: menu lateral recolhível (#16232D) agrupado em Principal,
  Gestão e Sistema; itens são `TPanel` + `TVirtualImage` + `TLabel` (cliques ligados no
  .dfm, `Caption` acessível e dica no modo recolhido); só aparecem módulos existentes
  e permitidos pelo RBAC. Cabeçalho com página, empresa, estabelecimento, estilo, tema,
  notificações (vazio: módulo inexistente) e usuário. Rodapé com estado real da API
  (verificado a cada 30 s) e versão. Teclado: Ctrl+1..6 e Ctrl+B.
- **Paleta semântica** (`TUiPalette`): escuro #111827/#1F2937/#2DD4BF, claro
  #F3F6FA/#FFFFFF/#0F766E. Aplicada apenas a superfícies marcadas; controles nativos
  seguem o VCL Style. O botão de tema alterna Glow ↔ Windows Modern; o combo de estilo
  continua permitindo qualquer estilo instalado.
- **Dashboard**: quatro indicadores, movimento de vendas, vendas por canal (TeeChart
  Standard do Delphi, sem dependência nova), mapa do salão, pedidos recentes e atalhos.
  Sem endpoints de vendas/pedidos/atendimento, os blocos mostram "indisponível"; o mapa
  usa as mesas reais (sem ocupação). Valores fictícios só com **Modo demonstração**,
  sempre identificados. Atalhos só para operações existentes e permitidas.
- **Ícones**: desenhos SVG originais deste projeto (`scripts/icons.py`, sem conjunto de
  terceiros), rasterizados em PNG 24/48 px por `IconRasterizer` (Skia do Delphi) e
  embutidos em `TImageCollection` no módulo `TIconsModule` (.dfm). O executável não
  depende do Skia. Regenerar: `scripts\generate-icons.cmd`.
  Usar `TVirtualImage` para ícones: `TButton`/`TSpeedButton` com `TVirtualImageList`
  não exibiram o ícone sob VCL Styles nesta instalação (verificado; lista renderiza
  corretamente fora dos botões).
- **Frames embutidos** (`inline`) no .dfm do formulário principal, pois `TPageControl`
  com `ActivePage` exige janela-mãe durante a carga.

## Consequências e limites

Validado em 125% de escala (monitor de teste) com janelas 1366×768 a 2560×1440.
O tamanho mínimo é 1180×680 lógicos: em 1280×720 físicos com 125% (1024×576 lógicos)
a janela não cabe; 1280×720 a 100% não foi verificado nesta máquina. Itens de menu em
`TPanel` não recebem foco por Tab (há atalhos de teclado). Notificações, vendas,
pedidos e atendimento aguardam seus módulos.
