# Sage Hospitality — identidade Web aprovada

Substitui as identidades vermelha/branca e verde-azulada anteriores. Escopo exclusivamente Web:
portal, administrativo, PDV, salão, KDS, painel público, rastreio, tablet e login. Referência
visual: [mockup do login Sage](../ui-mockups/sage-login.html). A imagem aprovada na conversa deve
ser adicionada como `sage-login-reference.png` quando disponível localmente.

Não altera o Desktop VCL nem cria outro design system: atualiza os tokens existentes
(`src/web/src/shared/theme/tokens.ts` e `muiTheme.ts`) e o CSS do administrativo.

## Tokens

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

Vermelho existe apenas em estados semânticos (erro, cancelado, perigo, atraso crítico). Nunca como
cor institucional. Estados operacionais mantêm a semântica existente e exigem texto e ícone além
da cor, com contraste AA no claro e no escuro.

Fontes locais, sem CDN: `system-ui` para texto e serifa institucional (`Georgia`) apenas em títulos
de marca. Espaçamento base 8; raios 12px (controles) e 20px (cards); bordas 1px discretas; sombras
suaves; alvos de toque ≥48px; foco visível. Textura de fundo em gradientes radiais leves de
sálvia/champagne, sem imagens externas. Tokens compartilhados: `shared/theme/tokens.ts` e
`shared/theme/muiTheme.ts`; o administrativo usa `apps/admin/styles.css` em paridade com os tokens.
Não duplicar tema.

## Login

Composição em duas áreas, separando arte decorativa de componentes funcionais:

1. **Institucional** — verde profundo, arte gastronômica em SVG (`SageArt.tsx`: prato, talheres,
   taça, cítrico e ervas; sem círculos abstratos), marca, título serifado e pilares da operação.
2. **Autenticação** — marfim texturizado, botão de tema, cartão de vidro fosco com
   `backdrop-filter`, campos com ícone, mostrar senha, botão verde profundo e recuperação de senha
   no diálogo, usando o contrato existente `/v1/password/forgot` e `/reset`.

Não incorporar o screenshot como interface nem usá-lo como fundo do formulário: campos e ações são
React/MUI reais. Fotografia gastronômica local é permitida apenas na área institucional, nunca como
fundo de módulos operacionais. Não inventar logotipo oficial nem fluxo de recuperação. Responsivo:
no celular o painel institucional vira banner compacto, com prioridade para o formulário.

## Módulos

Portal e dashboard: vidro moderado, hierarquia e ícones. Cardápio: fotos reais 4:3 com
`object-fit: cover` e sem filtros, superfícies neutras, chips e preços legíveis. PDV/salão:
densidade funcional, ações verdes, estados semânticos. KDS e painel público: superfícies opacas,
alto contraste e leitura à distância para legibilidade e desempenho. Rastreio: projeção pública
existente, sem atores, motivos, valores ou dados privados. Vidro apenas em superfícies
selecionadas (blur 12–20px, fallback opaco); textura SVG/CSS local discreta. Sem overflow,
sobreposição ou textos truncados.

## Execução

Preservar contratos, autenticação, permissões, rotas, regras comerciais e DFMs. Para alterações
exclusivamente visuais: build Web uma vez, sem Playwright, screenshots, automação de janelas,
regressão completa ou `validate.py`; o proprietário valida manualmente. Publicar o build no
diretório real do serviço e garantir o mesmo artefato no instalador; não publicar release sem
autorização. Relatório curto. Esta regra prevalece sobre gates visuais automatizados anteriores
para esta tarefa.
