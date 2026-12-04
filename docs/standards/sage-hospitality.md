# Sage Hospitality — identidade visual Web

Aprovada pelo proprietário em 2026-12-04. Vale para todo o cliente Web (portal, administrativo,
PDV, salão, KDS, painel público, rastreio, tablet e login). Não altera o Desktop VCL nem o
design system existente: apenas atualiza `src/web/src/shared/theme/tokens.ts` e o CSS do admin.

## Paleta

| Papel | Claro | Escuro |
| --- | --- | --- |
| Fundo | `#F6F2E9` marfim | `#101915` |
| Superfície | `#FFFDF7` | `#17231D` |
| Verde profundo (primário) | `#1E4A3B` | `#9DBFA6` |
| Sálvia | `#8FA68C` | `#7E9479` |
| Champagne | `#BFA26A` | `#D6BC86` |
| Texto | `#20302A` | `#F2EFE7` |
| Texto secundário | `#5A6A60` | `#B9C4B8` |
| Borda | `#DED6C5` | `#2E4038` |
| Perigo/erro | `#B3413A` | `#F08A82` |

Vermelho existe apenas em estados semânticos (erro, cancelado, perigo). Nunca como cor
institucional. Estados operacionais continuam exigindo texto e ícone além da cor.

## Tipografia e forma

- Texto: pilha local `system-ui` (sem CDN).
- Títulos institucionais: serifa local `Georgia` (sem webfont).
- Raios 12px (controles) e 20px (cards); bordas 1px discretas; sombras suaves.
- Alvos de toque ≥48px; foco visível; WCAG AA mantido (`tokens.test.ts`).
- Textura de fundo: gradientes radiais leves de sálvia/champagne, sem imagens externas.

## Login

Composição em duas áreas, separando arte decorativa de componentes funcionais:

1. **Institucional** — verde profundo, arte gastronômica em SVG (`SageArt.tsx`: prato,
   talheres, taça, cítrico e ervas), marca, título serifado e pilares da operação.
2. **Autenticação** — marfim texturizado, botão de tema, cartão translúcido com
   `backdrop-filter`, campos com ícone, visibilidade de senha, botão verde profundo e
   recuperação de senha no diálogo (contrato existente `/v1/password/forgot` e `/reset`).

Não usar a imagem do mockup como fundo do formulário. Responsivo: no celular a área
institucional vira um banner compacto e o cartão ocupa a largura disponível.

## Aplicação

- Tokens compartilhados: `shared/theme/tokens.ts` e `shared/theme/muiTheme.ts`.
- Administrativo: `apps/admin/styles.css` (variáveis em paridade com os tokens).
- Portal e login: superfícies translúcidas seletivas; restante das telas usa superfícies
  sólidas para legibilidade e desempenho (KDS e painel público).
- Fotos do cardápio continuam 4:3 com `object-fit: cover`, sem filtros.
