# Release 0.9.27 — grid bloqueado durante a edição e estado preservado

## Correção

- Durante Novo/Editar, o grid e a barra de consulta (pesquisa, filtros, paginação e ações)
  ficam desabilitados; o registro em edição é a única fonte de dados ativa.
- O estado de edição pertence ao frame/controller, que permanecem vivos ao navegar pelo menu
  lateral. Sair e voltar mantém o editor aberto, os campos digitados e o grid bloqueado até
  Salvar ou Cancelar.
- Cancelar/Salvar reativam o grid; a seleção e os filtros são preservados.
- O grid desabilitado também é apresentado visualmente esmaecido.

## Validação

- Passagem única na interface real: edição de mesa, grid desabilitado, navegação para Usuários,
  retorno ao Salão com estado preservado e Cancelar reativando o grid
  (`build/evidence/desktop-state/`).
- DUnitX: 125/125 e 48/48.

## Limite conhecido

A troca de empresa/estabelecimento no cabeçalho é uma mudança de contexto e deve ser feita
fora de uma edição; não é tratada como simples navegação lateral.
