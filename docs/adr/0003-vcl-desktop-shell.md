# ADR-0003: shell administrativo VCL, páginas em frames e cliente HTTP

- **Status:** Aceito para a infraestrutura visual da Etapa 2.1; componentes
  pintados à mão e `TUiPalette` substituídos pelo [ADR-0007](0007-vcl-screens-designed-in-dfm.md).
- **Data:** 2026-11-28
- **Origem:** solicitação explícita da Etapa 2.1; não aprova regras comerciais.

## Contexto

A Etapa 2 preparou persistência e React, mas ainda não possuía cliente VCL.
Precisamos validar navegação, temas e componentes Windows sem acoplar a interface
ao SQLite nem implementar módulos comerciais sem contratos aprovados.

## Decisão

- Criar `RhemAliceFood.Desktop.dpr`, executável independente do servidor Indy.
  O cliente não referencia Domain, FireDAC, SQLite ou a Infrastructure do servidor.
- Usar um formulário principal e uma única área de páginas em `TFrame`, sem MDI.
  Manter três páginas demonstrativas instanciadas para preservar filtros e entradas
  temporárias entre navegações. O formulário é dono dos frames e os libera ao fechar.
- Disponibilizar componentes de apresentação reutilizáveis: superfícies, navegação
  com teclado, indicadores, gráfico ilustrativo, mapa, filtro, página, listagem e
  formulário-base. Eles não consultam banco, calculam preços ou validam cadastros.
- Concentrar VCL Styles em `TThemeManager`. Carregar apenas `.vsf` válidos do
  diretório local de estilos, enumerando nomes reais pelo `TStyleManager`.
  A compilação copia somente WindowsModern e WindowsModernDark encontrados no
  Redist instalado. Eles ficam em `build/delphi/styles`, fora do versionamento.
- Escolher o estilo claro pelo metadado do arquivo WindowsModern quando presente;
  caso contrário, iniciar no estilo nativo. Preferência salva prevalece sobre o padrão.
  Estilo salvo ausente ou ilegível faz fallback nativo com aviso na barra de status.
  Estilos inválidos produzem avisos; erro de gravação nunca é apresentado como sucesso.
- Persistir somente o nome do estilo por usuário em
  `%LOCALAPPDATA%\RhemAliceFood\Desktop\theme.txt`. Permitir caminho absoluto por
  `RHEMALICE_FOOD_DESKTOP_DATA_DIR`. Não usar SQLite para preferências do cliente.
- Separar a paleta semântica (`TUiPalette`) do mecanismo de estilos. As superfícies,
  tipografia e cores provisórias seguem a linguagem React; controles nativos seguem
  o estilo instalado. Não criar `.vsf` próprio nem reproduzir a identidade de terceiros.
- Preparar `IHealthClient` e `IHttpTransport` para testar o contrato sem rede.
  Usar `System.Net.HttpClient` do Delphi instalado no transporte real, com conexão
  de 2s, resposta de 3s e redirecionamentos desativados. Conectar apenas ao loopback
  e à porta configurada em `RHEMALICE_FOOD_API_PORT`, igual à do servidor.
- Consultar exclusivamente `GET /health`, validando HTTP, JSON, `status` e request ID.
  Não há autenticação, credenciais nem política de acesso inventada no cliente.
  Verificações são manuais; disponibilidade do processo não transforma dados fictícios
  em reais nem garante prontidão dos futuros módulos.
- Executar a consulta numa thread dedicada, sem controles VCL no worker.
  Um timer da thread principal coleta o resultado após a conclusão; não há callbacks
  enfileirados retendo um formulário destruído. Ao fechar, aguardar o pedido em curso.
- Adicionar Playwright como dependência livre somente de desenvolvimento para validar
  o React no Chrome instalado. Manter Vitest e TypeScript estrito, inclusive nos
  arquivos de testes de navegador. Capturas e logs ficam em `build/evidence`.

## Consequências e limites

O cliente continua útil como demonstração com o servidor desligado, exibindo falha
real ao verificar a API. Não há serviços comerciais ou gravações cadastrais.
Os arquivos VCL Styles precisam acompanhar o executável para reaplicar um estilo;
o estilo nativo sempre permanece disponível. A instalação deve preservar os termos
da licença Delphi existente; não foi adicionada uma biblioteca comercial.

O mapa e o gráfico são controles de apresentação, sem ações sobre mesas ou vendas.
Exigem revisão com leitores de tela, alto contraste e múltiplos monitores/DPI antes
de uso operacional. Confirmar layouts e identidade com usuários continua pendente.

## Alternativas

MDI foi descartado pela orientação desta etapa. Acesso FireDAC no desktop violaria
a separação cliente/API. Bibliotecas visuais pagas não são necessárias. Horse não
substitui o Indy nesta entrega. Temas web e VCL compartilham semântica visual,
sem tentar compartilhar seus mecanismos de renderização.
