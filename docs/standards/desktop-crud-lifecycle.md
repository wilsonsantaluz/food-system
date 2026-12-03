# Ciclo de vida dos CRUDs Desktop — obrigatório

## Consulta e edição
Todo CRUD administrativo abre em consulta (Browsing): editor oculto, sem reservar espaço; grid ocupa toda a área útil restante, com toolbar, filtros, ordenação e paginação conforme padrão Rhema. Seleção simples não abre edição. Novo, Editar no menu do grid e duplo clique autorizado iniciam Creating/Editing. Durante a edição, o grid e sua barra de consulta ficam desabilitados; a tela mantém o estado de edição ao navegar pelo menu lateral, até Salvar ou Cancelar. O editor é um frame/painel dentro da área de trabalho existente, nunca um TForm modal para CRUD comum. Pode expandir lateralmente ou substituir a consulta conforme referência aprovada; ao fechar, o grid recupera toda a área. Não alterar telas operacionais (mapa de mesas, pedidos etc.) indiscriminadamente.

## Transições e controller
Reutilizar controller base existente, sem duplicar infraestrutura. Estados explícitos Browsing, Creating, Editing, Saving (ou equivalentes existentes). Novo limpa dados; Editar carrega registro selecionado; Cancelar descarta alterações conforme política vigente, fecha editor e retorna à consulta; Salvar aguarda confirmação da API, fecha editor e atualiza grid somente em sucesso; falha mantém editor e dados. Preservar filtros, ordenação e seleção quando possível. Atualizar não abre editor. Impedir envio duplicado, callbacks obsoletos e acesso a view destruída. Respeitar MVC, DFM e Delphi 13. Não introduzir TAction/TActionList.

## Estado de Salvar e Cancelar — RF-10

Requisito aprovado pelo responsável em 2026-12-03. O estado de edição deve
distinguir formulário sem alterações, formulário com alterações e gravação em
andamento. Abrir o editor não é suficiente para habilitar Salvar.

| Situação | Salvar | Cancelar |
| --- | --- | --- |
| Consulta, editor fechado | Não disponível | Não disponível |
| Registro existente recém-carregado | Desabilitado | Habilitado; fecha o editor |
| Novo sem dados informados pelo operador | Desabilitado | Habilitado; fecha o editor |
| Dados novos ou alteração pendente | Habilitado, sujeito às validações | Habilitado; descarta a edição e fecha |
| Valores restaurados ao estado inicial | Desabilitado | Habilitado; fecha o editor |
| Gravação em andamento | Desabilitado; não reenviar | Disponível para fechar o editor |
| Falha de gravação com dados pendentes | Habilitado para nova tentativa | Habilitado; fecha o editor |

Comparar os dados editáveis ao estado inicial carregado/limpo, considerando as
mesmas normalizações do contrato (por exemplo, espaços removidos no envio).
Mudanças programáticas durante carga, mensagens de validação e alternância de
tema não contam como edição. Campos de texto, seleções, números, marcações e
coleções persistidas pelo mesmo Salvar devem participar dessa avaliação.
Ações independentes, como gerar código de mesa, seguem seu próprio contrato e
não simulam alteração dos campos do cadastro.

Cancelar fecha a edição mesmo sem mudanças. Fechar durante uma requisição já
enviada não significa desfazer a gravação no servidor: o controller deve tratar
a conclusão sem reabrir o editor, sobrescrever uma nova edição ou acessar uma
view destruída. Não introduzir uma nova confirmação de descarte por este requisito.

### Critérios de aceite

1. Editar um registro: Salvar começa desabilitado e Cancelar fecha o editor.
2. Alterar texto, seleção, número ou marcação: Salvar habilita; restaurar todos
   os valores originais o desabilita.
3. Novo: sem preenchimento, Salvar desabilitado; informar dados habilita Salvar.
   Campos obrigatórios continuam validados antes de qualquer envio.
4. Cancelar com ou sem alterações fecha o editor e preserva filtros, ordenação,
   paginação e seleção da consulta, sem enviar gravação.
5. Salvar não envia duas requisições simultâneas. Sucesso fecha o editor; falha
   mantém os dados e permite corrigir/tentar novamente, se o editor continuar aberto.
6. Fechar durante gravação e abrir outro registro não permite que a resposta
   anterior feche ou modifique o novo editor.
7. Confirmar visualmente estados habilitado/desabilitado, foco, hover, teclado
   e separação dos botões nos temas claro/escuro e na escala do cliente.

### Lacunas verificadas antes da implementação em 2026-12-03

`TGridCrudController.SetEditing` atribui o mesmo `AEnabled` a Salvar e Cancelar.
`EditRecord` carrega o registro e chama `SetEditing(True)`; `NewRecord` também
chama esse método. Não há comparação com o estado inicial nem controle de
alterações pendentes. `Save` usa o bloqueio de concorrência de `FWriteRunner`,
mas não atualiza a habilitação do botão durante o envio. `Cancel` já limpa e
fecha o editor; a resposta de gravação em andamento precisa ser revisada para
respeitar uma edição posterior. Esta análise não comprova conformidade dos
demais diálogos independentes, que devem ser inventariados na implementação.

### Implementação do RF-10

O controller captura `OnEditorState` ao abrir Novo/Editar e compara esse estado
nos eventos de alteração ligados no DFM. Cada tela declara apenas os campos
persistidos pelo seu Salvar, sem executar `OnBuild` para detectar mudanças.
Campos numéricos, valores monetários e referências usam seus valores normalizados;
PIN, imagem, endereço e geração de código com gravação independente não alteram
o estado do cadastro principal. A senha inicial do usuário só é limpa após
sucesso, permitindo nova tentativa após falha.

Salvar verifica alterações e bloqueio de gravação também no controller, além da
habilitação visual. Cancelar permanece disponível com o editor aberto. Cada
abertura/fechamento invalida a identificação da edição anterior: sua resposta
nunca fecha uma edição posterior. Sucesso antigo atualiza a consulta quando
seguro, ou agenda a atualização para depois do fechamento da edição atual;
falhas continuam sendo informadas.

Terminal e Estação possuem o mesmo comportamento nos seus diálogos existentes.
As operações de pedidos/caixa não foram convertidas em cadastros. O contorno
secundário de Cancelar delimita sua área, com 12 pixels lógicos de separação.

**Situação:** implementado, com testes automatizados e validação real de mesas e
terminal. Evidências, comandos e limitações em
[desktop-editor-actions-validation.md](../architecture/desktop-editor-actions-validation.md).

## Composição
Frame-base e cards Rhema obrigatórios; margens entre toolbar, grid e editor; rótulos visíveis, campos alinhados, sem sobreposição ou recorte. Conteúdo rolável quando necessário, rodapé de ações sempre acessível. Valores monetários em reais na UI, centavos apenas no contrato interno. Não expor detalhes técnicos ao operador.

## Navegação e PIN
Clientes é módulo independente no menu Gestão, não botão dentro de Catálogo. Atendentes reutilizam usuários e perfis existentes. Edição de usuário deve apresentar seção visível de PIN de atendimento, situação, geração/redefinição e revogação conforme API e permissões. PIN em claro somente na geração autorizada; nunca recuperar PIN armazenado ou expor hash. Modais reservados a operações pontuais (confirmação, exibição de PIN, pareamento), não CRUD principal.

## Gate obrigatório
Validar consulta inicial, seleção simples, Novo, Editar, Cancelar, Salvar com sucesso e falha, retorno do grid à largura total, preservação de filtros, teclado, tema claro/escuro e resolução reduzida. Capturar consulta e edição reais, inclusive rodapé e seção PIN. Validar criação de usuário/garçom e abertura de atendimento no tablet pela UI, sem inserts SQL. Se não for possível executar, declarar pendência; compilação não equivale a homologação.
