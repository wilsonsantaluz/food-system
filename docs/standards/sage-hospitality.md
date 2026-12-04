# Sage Hospitality — identidade Web aprovada

Substitui a identidade vermelha/branca e verde-azulada anteriores. Escopo exclusivamente Web. Referência visual: [login Sage](../ui-mockups/sage-login.html). A imagem aprovada na conversa deve ser adicionada como sage-login-reference.png quando disponível localmente.

## Tokens
Light: primary #465D4E, sage #64786A, selected #DCE5DB, background #F5F1EB, surface #FFFFFF, text #242927, muted #575F58, accent #B59A70.
Dark: background #19211D, surface #29332D, primary #A9C2AE (texto #19211D), text #F5F1EB, muted #C0CBC2. Vermelho reservado a erros, cancelamentos e atrasos críticos. Preservar semântica operacional existente, texto e ícones. Contraste AA.
Atualizar tokens.ts, muiTheme.ts, styles.css e componentes existentes; não duplicar tema. Fontes locais Inter/Manrope se disponíveis, fallback system-ui; serifada institucional apenas em títulos de marca. Espaçamento 4/8/12/16/24/32; cards 16–20px, campos 10–12px, toque 48px.

## Login
Composição desktop 44/56: painel institucional verde profundo à esquerda, arte gastronômica (prato, ervas, talheres, ambiente de restaurante; sem círculos abstratos), marca e mensagem curta; à direita fundo marfim texturizado e card de vidro fosco, título serifado, campos com ícones, mostrar senha, recuperação real se suportada, botão verde e seletor claro/escuro. Fotografia gastronômica local permitida apenas na área institucional, conforme referência aprovada; não usar fotografia como fundo de módulos operacionais. No celular priorizar formulário, reduzir arte. Não incorporar screenshot como interface: campos e ações reais em React/MUI. Sem CDN. Não inventar logotipo oficial nem fluxo de recuperação.

## Módulos
Portal e dashboard: vidro moderado, hierarquia e ícones. Cardápio: fotos reais 4:3, superfícies neutras, chips e preços legíveis. PDV/salão: densidade funcional, ações verdes, estados semânticos. KDS/painel: superfícies opacas, alto contraste e leitura distante. Rastreio: projeção pública existente, sem atores, motivos, valores ou dados privados. Glass apenas em superfícies selecionadas (blur 12–18px, fallback opaco); textura SVG/CSS local discreta. Sem overflow, sobreposição ou textos truncados.

## Execução
Preservar contratos, autenticação, permissões, rotas, regras comerciais e DFMs. Para alterações exclusivamente visuais: build Web uma vez, sem Playwright, screenshots, automação de janelas, regressão completa ou validate.py. Proprietário valida manualmente. Publicar build no diretório real do serviço e garantir mesmo artefato no instalador; não publicar release sem autorização. Relatório curto. Esta regra prevalece sobre gates visuais automatizados anteriores para esta tarefa.
