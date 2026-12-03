# RF-10 — implementação e validação das ações de edição

Data: 2026-12-03. Origem: responsável solicitou habilitação conforme alterações,
Cancelar disponível para fechar e separação visual perceptível entre os botões.

## Implementação

- 17 editores: produtos, categorias, unidades, disponibilidade; ambientes, mesas;
  cardápios, itens, preços; grupos, empresas, estabelecimentos; setores de
  impressão, vínculos; usuários, perfis; clientes.
- Diálogos Terminal e Estação usam o mesmo critério de estado inicial e alterado.
- Eventos de campos continuam ligados nos DFM. A comparação usa apenas campos
  do respectivo Salvar, sem executar validações nem efetuar chamadas à API.
- Salvar desabilita sem alterações e durante envio. Cancelar continua disponível.
  A guarda também existe no método de gravação, cobrindo chamada por teclado/código.
- Falhas preservam valores; sucesso fecha e atualiza a consulta. Uma resposta
  anterior não fecha nem modifica a edição aberta depois dela.
- Cancelar secundário com contorno e intervalo de 12 pixels lógicos. A aparência
  foi conferida com referência à biblioteca de mocks e aos tokens existentes.

## Testes automatizados

`scripts\test-delphi.cmd`, com saída isolada em `build/editor-actions`.
`RhemAliceFood.CrudActions.Tests` cobre:

- Novo/Editar sem alterações, texto/marcações alterados e restaurados, espaços
  normalizados, Cancelar com formulário limpo e alterado.
- Falha de validação sem envio, falha da API preservando os dados e nova tentativa.
- Bloqueio de envio duplicado e botões durante requisição controlada por eventos.
- Cancelar durante envio, abrir outro cadastro, concluir o envio anterior e
  manter os novos dados; atualizar a consulta após fechar a nova edição.
- Os 17 editores instanciados dos DFM reais: estado inicial, eventos dos campos,
  restauração dos valores e contorno/margem de Cancelar.
- Estado dos diálogos Terminal e Estação.

Também executados `npm test -- --run` e `npm run build` em `src/web`.
Resultado final: 125 testes do núcleo, 46 testes Desktop e 77 testes web
aprovados, sem falhas. O teste adicional de carregamento de permissões foi
incluído após a suíte completa e validado na última compilação com a execução
do runner Desktop. Compilação Delphi 13 Florence e build web concluídos.
Logs locais: `build/editor-actions-tests.log`, `editor-actions-desktop-tests.log`,
`editor-actions-web-tests.log` e `editor-actions-web-build.log`.

## Interface real

Comando: definir `RHEMALICE_FOOD_BUILD_DIR` para o diretório compilado e executar
`python scripts/test-editor-actions-ui.py`. Requer desktop Windows interativo,
pywinauto e Pillow. O teste cria servidor, banco e perfil temporários, usa login
e API reais e encerra somente os processos que iniciou.

- Editar mesa: Salvar inicialmente desabilitado, Cancelar habilitado.
- Alterar/restaurar texto, espaços, número, ambiente e situação ativa.
- Alternar temas sem marcar alterações; capturar estado limpo e alterado/hover.
- Rejeitar identificação vazia sem mudar o dado salvo; corrigir, gravar e fechar.
- Reabrir e cancelar sem mudanças; iniciar Novo, preencher e cancelar sem criar.
- Terminal: carregar nome existente, alterar/restaurar e cancelar sem mudanças.
- Glow e Windows, 125% / 120 DPI: intervalo medido de 15 pixels físicos nos dois
  temas. Sem interseção entre os botões, agora delimitados pelo contorno.

Capturas e resultados: `build/evidence/editor-actions/` (`table-clean-*.png`,
`table-dirty-hover-*.png`, `terminal-clean-dark.png`, `results.json`).

## Limitações e diferenças

Validação visual real em mesas e terminal; demais editores cobertos pelos testes
dos DFM, sem alegação de homologação visual de cada tela. Combos mantêm a aparência
nativa do VCL Style, diferente do mock HTML. Não houve abertura dos formulários
no designer da IDE nem conferência em outros monitores/DPI. Aceite visual final
do responsável permanece pendente. Nenhuma release ou instalador foi publicado
por esta alteração, e nenhum banco/configuração do cliente foi utilizado.
