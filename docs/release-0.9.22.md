# Release 0.9.22 — edição de mesas e geração do código pelo grid

## Correções

- **Editar mesa:** o menu de contexto e o duplo clique chamavam apenas o foco do campo;
  como a seleção simples deixou de abrir o editor, a edição não carregava o registro. Agora
  acionam `TGridCrudController.EditRecord` e abrem a mesa selecionada.
- **Gerar código da mesa:** incluído como ação da linha no grid. Abre a mesa e gera o código
  curto no editor, onde pode ser lido e impresso. Sem isso o garçom não conseguia iniciar o
  atendimento no tablet.
- **Menu do grid:** ações de ambientes e mesas receberam ícones, alinhados aos menus de
  terminais. O menu de mesa agora apresenta Editar, Gerar código, Inativar, Ativar e Excluir.

## Validação

- Uma passagem pela interface real: menu de contexto com ícones, edição salva na API e
  geração do código pela ação do grid (`SVN-V5J` no teste).
- DUnitX: 125/125 e 40/40.
