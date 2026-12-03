# Ciclo de vida dos CRUDs Desktop — obrigatório

## Consulta e edição
Todo CRUD administrativo abre em consulta (Browsing): editor oculto, sem reservar espaço; grid ocupa toda a área útil restante, com toolbar, filtros, ordenação e paginação conforme padrão Rhema. Seleção simples não abre edição. Novo, Editar no menu do grid e duplo clique autorizado iniciam Creating/Editing. O editor é um frame/painel dentro da área de trabalho existente, nunca um TForm modal para CRUD comum. Pode expandir lateralmente ou substituir a consulta conforme referência aprovada; ao fechar, o grid recupera toda a área. Não alterar telas operacionais (mapa de mesas, pedidos etc.) indiscriminadamente.

## Transições e controller
Reutilizar controller base existente, sem duplicar infraestrutura. Estados explícitos Browsing, Creating, Editing, Saving (ou equivalentes existentes). Novo limpa dados; Editar carrega registro selecionado; Cancelar descarta alterações conforme política vigente, fecha editor e retorna à consulta; Salvar aguarda confirmação da API, fecha editor e atualiza grid somente em sucesso; falha mantém editor e dados. Preservar filtros, ordenação e seleção quando possível. Atualizar não abre editor. Impedir envio duplicado, callbacks obsoletos e acesso a view destruída. Respeitar MVC, DFM e Delphi 13. Não introduzir TAction/TActionList.

## Composição
Frame-base e cards Rhema obrigatórios; margens entre toolbar, grid e editor; rótulos visíveis, campos alinhados, sem sobreposição ou recorte. Conteúdo rolável quando necessário, rodapé de ações sempre acessível. Valores monetários em reais na UI, centavos apenas no contrato interno. Não expor detalhes técnicos ao operador.

## Navegação e PIN
Clientes é módulo independente no menu Gestão, não botão dentro de Catálogo. Atendentes reutilizam usuários e perfis existentes. Edição de usuário deve apresentar seção visível de PIN de atendimento, situação, geração/redefinição e revogação conforme API e permissões. PIN em claro somente na geração autorizada; nunca recuperar PIN armazenado ou expor hash. Modais reservados a operações pontuais (confirmação, exibição de PIN, pareamento), não CRUD principal.

## Gate obrigatório
Validar consulta inicial, seleção simples, Novo, Editar, Cancelar, Salvar com sucesso e falha, retorno do grid à largura total, preservação de filtros, teclado, tema claro/escuro e resolução reduzida. Capturar consulta e edição reais, inclusive rodapé e seção PIN. Validar criação de usuário/garçom e abertura de atendimento no tablet pela UI, sem inserts SQL. Se não for possível executar, declarar pendência; compilação não equivale a homologação.
