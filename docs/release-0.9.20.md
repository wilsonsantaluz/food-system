# Release 0.9.20 — consolidação dos cadastros e navegação do Desktop

## Escopo

- CRUD administrativo padronizado em consulta/edição: grid maximizado, editor oculto até
  Novo/Editar/duplo clique, Cancelar restaurando a consulta e Salvar aguardando a API.
- Clientes como tela independente no grupo **Gestão**, com endereços, CPF/CNPJ e telefone
  normalizados e limite de fiado em reais.
- Usuários/perfis em área própria, com vínculos e seção de PIN (situação, gerar, redefinir,
  revogar e exibição única do valor).
- Menu lateral reorganizado em **Operação**, **Catálogo** e **Gestão**.
- Barras de ações agrupadas em cards Rhema com superfície, margem e padding; botões não ficam
  soltos nem encostados no conteúdo.
- Editores de Mesas, Itens de cardápio, Estabelecimentos e parâmetros fiscais sem campos ou
  rodapé cortados.

## Validação

- Compilação Delphi completa.
- DUnitX: `125/125` e `40/40`.
- Homologação pela interface real: cliente, edição/cancelamento, endereço, usuário, perfil com
  permissões, vínculo e PIN (gerar/redefinir/revogar).
- Capturas de evidência em `build/evidence/desktop-consolidation/` e
  `build/evidence/desktop-actions/`.

## Pendências conhecidas

- Capturas no tema claro e em resolução reduzida/High DPI.
- Homologação visual do atendimento no tablet pela PWA.
- Aprovação visual do responsável após esta publicação.
