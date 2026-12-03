# Consolidação funcional e visual do Desktop — 2026-12-02

Missão de correção da consistência visual e operacional dos cadastros administrativos.
Normas aplicadas: `docs/standards/desktop-crud-lifecycle.md`, `desktop-design-system.md`,
`desktop-layout-rules.md`, `desktop-modal-rules.md` e `desktop-visual-validation.md`.

## Infraestrutura de CRUD

- `TGridCrudController` agora trabalha em consulta/edição explícitas:
  - o editor nasce oculto e não reserva espaço;
  - seleção simples não abre o editor;
  - Novo, Editar no menu e duplo clique (`OnRowActivate`) abrem o editor;
  - Cancelar descarta os campos, fecha o editor e restaura a consulta;
  - Salvar mantém o editor aberto enquanto a API não confirma e fecha somente no sucesso;
  - filtros, ordenação, página e seleção permanecem carregados.
- `ReplaceList` permite que o editor ocupe a área da consulta em formulários largos
  (Clientes e Usuários), voltando ao grid ao cancelar/salvar.
- `OnEditingChanged` permite ocultar métricas/abas durante a edição, evitando campos e rodapé
  cortados em resoluções menores.
- A API continua sendo a única validação de regra; a tela apenas monta o JSON e mostra o erro.

## Cadastros corrigidos

- **Clientes:** módulo independente no grupo **Gestão** do menu, com:
  - consulta em grid maximizado;
  - editor embutido oculto, em cards de dados do cliente, contato/fiado e endereços;
  - limite de fiado exibido em reais e convertido para centavos no contrato;
  - máscaras de CPF/CNPJ e telefone com normalização para dígitos;
  - endereços com inclusão, edição e remoção pela API.
- **Usuários e perfis:**
  - editor em área própria, sem controles cortados;
  - seções de identificação, credenciais, vínculos e PIN;
  - PIN com situação, geração (exibição única em modal), redefinição e revogação;
  - vínculo de perfil com estabelecimento pela interface.
- **Menus e cardápios:** editor de item sem controles sob o rodapé.
- **Salão e mesas:** editor de mesa sem campos cortados; rótulo do código da mesa corrigido.
- **Organização:** editor de estabelecimento com todos os campos e rodapé acessíveis.
- **Catálogo:** mantido o editor lateral; editor oculto até Novo/Editar em todas as abas.
- **Menu lateral:** grupos reorganizados em **Operação**, **Catálogo** e **Gestão**;
  itens sem sobreposição; Clientes no grupo Gestão.
- **Barras de ações:** todos os rodapés de formulário e grupos de ações passaram a usar
  `TRhemCard` com `Variant = cvSubtle`, margem superior e padding interno. Nenhum botão fica
  solto sobre campos, grids ou mensagens (Clientes e parâmetros fiscais foram os casos apontados).

## Testes e evidências

- Compilação Delphi 13 Florence concluída (`scripts\build-delphi.cmd`).
- DUnitX: `RhemAliceFood.Tests.exe` 125/125 e `RhemAliceFood.Desktop.TestRunner.exe` 40/40.
- Homologação pela interface real (servidor e banco temporários):
  criar/editar/cancelar cliente, cadastrar endereço, criar usuário, criar perfil com permissões,
  vincular perfil ao estabelecimento, gerar/redefinir/revogar PIN.
- Capturas reais: `build/evidence/desktop-consolidation/`.
- Relatório da execução: `build/evidence/desktop-consolidation/report.json`.

## Pendências declaradas

- Capturas no tema claro das telas consolidadas.
- Validação visual em resolução reduzida/High DPI além da janela de 1600×900 usada.
- Abertura do atendimento no tablet pela PWA usando o PIN criado no Desktop (o contrato da API
  permanece coberto pelos testes existentes; a homologação visual do tablet não foi executada).
- Aprovação visual do responsável antes de publicar release ou instalador.
