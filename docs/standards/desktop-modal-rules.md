# Formulários modais — padrão Rhema (normativo)

> **Revogado para a Central de acesso (2026-12-11):** a Central de acesso deixou de ser modal e virou uma tela do menu (frame `AccessCenterFrame`, página 12 do shell), sem rolagem horizontal. Telas de consulta e informação que o usuário mantém aberta enquanto trabalha seguem o padrão de tela (frame), não o de modal.

## Estrutura obrigatória
O TForm modal é um host, não a superfície de composição dos campos. Hospedar o frame-base existente ou um frame de conteúdo compatível com ele, mantendo a linguagem visual Rhema. O frame deve conter cabeçalho, área de conteúdo organizada em cards Rhema e rodapé de ações. Se o projeto já possuir um host modal oficial, reutilizá-lo. Não criar outro host concorrente.

## Cabeçalho
Título da operação, contexto quando útil e ícone conforme referência. Evitar cabeçalhos duplicados entre host e frame.

## Conteúdo
Campos dentro de cards, com margens internas e agrupamento semântico. Preservar cantos suavizados, tipografia e tema. Cadastros administrativos comuns não utilizam modal; seguir desktop-crud-lifecycle.md. Para PIN, pareamento e confirmação, utilizar composição compacta própria, sem transformar a operação em um formulário CRUD genérico.

## Rodapé
Ação primária e secundária em posições consistentes com a referência. Salvar não fecha o modal antes da confirmação da API. Erro mantém os dados digitados. Cancelar e fechar respeitam alterações pendentes conforme política existente. Durante envio, impedir duplicidade e manter feedback visível.

## Ciclo de vida
Controller controla abertura, eventos, operações assíncronas e fechamento conforme arquitetura vigente. Não acessar controles destruídos; não bloquear a UI. Definir owner, parent e responsabilidade de destruição explicitamente. Não usar TAction/TActionList. Validar Escape, Enter, foco inicial e navegação por teclado sem disparar gravações acidentais.

## Rejeitar
Form com edits e botões soltos, ausência de frame/card, rodapé fora da área visível, modal gigante para operação simples, tamanho insuficiente para DPI, fechamento antes do sucesso, cores e fontes incompatíveis.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.
