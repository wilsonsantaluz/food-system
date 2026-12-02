# Roadmap de homologação — Fase 9.9

Data: 02/12/2026. Base consultada: main, VERSION 0.9.14. Este documento é o plano de implementação, não um relatório de funcionalidades entregues.

## Requisitos revisados

1. Setup: recuperar a qualquer momento o QR Code inicial de configuração de dispositivos, sem reinstalar o sistema.
2. Salão e mesas > Terminais: simplificar a tela, maximizar o grid, abrir cadastro/edição e geração de código de pareamento em modais, adicionar ícones e dicas de contexto.
3. Terminais móveis: identificação inicial proveniente do dispositivo quando possível; não exigir nome manual nem vinculação permanente à mesa. A abertura do atendimento exige código pessoal do garçom e código da mesa. Avaliar expiração diária do PIN.
4. Clientes: disponibilizar cadastro administrativo e permitir CPF opcional na abertura do atendimento, associando o cliente à comanda para futuras iniciativas de CRM, promoções e descontos.

5. Exclusão: disponibilizar exclusão definitiva de registros administrativos elegíveis, mantendo inativação e reativação e protegendo dependências e histórico.

## Pré-análise do código existente

- Setup: src/delphi/setup/RhemAliceFood.Setup.Main.pas já contém SetupUrl e TSetupQrCode.Paint; preservar a entrega aprovada. Desktop/RhemAliceFood.Desktop.Network.pas já possui modal Rede e tablets e PaintQr usando ACBrDelphiZXingQRCode; atualmente alterna QR da PWA e da CA. Reutilizar, não duplicar gerador.
- Desktop/RhemAliceFood.Desktop.Floor.pas e DFM: TerminalEditor, FieldTerminalName, ComboTerminalTable, GridTerminal, PopupTerminalActions, ButtonTerminalCode e ButtonTerminalNetwork já existem. A refatoração é de apresentação e fluxo.
- ADR-0019 e fase 9.7: StartPage.tsx já solicita PIN de seis dígitos e código ABC-DEF; API POST /v1/tablet/session e serviço TableTerminals.StartAttendance já abrem/assumem comanda, registram atendente e mesa, bloqueiam terminal e tratam reenvio. ReadSession ainda permite bypass legado quando FixedTableId não está vazio. Revisar também Identity, pedidos, chamados e rotas, não apenas a tela.
- PairPage.tsx ainda informa vínculo com mesa; features/terminals/api.ts envia somente code no pareamento. API administrativa ainda aceita name e table_id; serviço Add/Update valida e grava ambos.
- Desktop.Users.pas já permite definir/revogar PIN em /v1/users/{id}/pin. Schema contém pin_lookup único, pin_hash Argon2id e estrutura da fase 9.7. StartAttendance usa SecretHash(APin) para lookup, vulnerável a enumeração offline de seis dígitos caso o banco vaze. Revisar também persistência de tentativas após exceção.
- Clientes: já existem Customers controller/service/repository/rules, CRUD declarativo /v1/companies/{c}/customers, customer_addresses, conta-corrente, CustomerPicker para fiado e orders.customer_id. Não criar entidades duplicadas. Inspecionar registro de recursos e navegação para confirmar lacunas do cadastro administrativo. Schema atual contém SQL Firebird; não presumir SQLite.
- Testes existentes: test-terminals-api.py, test-terminals-desktop.py, test-tablet-session-api.py, test-tablet-attendance-api.py, test-tablet-orders-api.py, test-customers-api.py, DUnitX Terminals/Customers e Vitest tablet/terminals, Playwright tablet-session-real. Reutilizar.
- Revisão estática, sem execução de builds, testes ou acesso ao banco do cliente. Não pressupõe que todas as funcionalidades existentes estejam homologadas.

## Fase 9.9.1 — Recuperação do QR de configuração

- Adicionar ação evidente Configurar celulares e tablets no Desktop, preferencialmente em Terminais, acessível também por atalho na navegação se adequado.
- Reutilizar modal Network, QR real e configuração efetiva do servidor; QR principal deve apontar para HTTP /setup, sem platform/step fixos. Exibir URL copiável, instrução Wi-Fi e impressão digital da CA para conferência. Manter diagnóstico e demais QR como opções secundárias.
- Não reinstalar, regenerar CA, abrir navegador automaticamente nem alterar Setup aprovado. Validar QR decodificado e acesso por aparelho na LAN.
- Aceite: fechar instalador, abrir Desktop e configurar novo dispositivo com o QR recuperado.

## Fase 9.9.2 — Usabilidade de Terminais

- Grid ocupa área principal; toolbar Novo terminal, Atualizar e Configurar dispositivos; preservar pesquisa, filtros, paginação e permissões existentes.
- Cadastro/edição em TForm modal com DFM, componentes e tema existentes; edição por duplo clique/Enter ou menu, seleção simples não deve abrir modal involuntariamente. Pareamento em modal independente com código, validade, copiar e instrução; respeitar uso único e expiração já existentes.
- Menu de contexto com ícones, editar, parear, revogar, ativar/desativar conforme estado/permissão; tooltip no grid e ação visível de pareamento. Preservar ETag, chamadas assíncronas e tratamento de erros. Não acessar banco no Desktop.
- Aceite: fluxo completo em resolução reduzida e alta, tema claro/escuro, teclado e mouse; sem editor permanente ou painel de código ocupando grid.

## Fase 9.9.3 — Terminal móvel e identificação

- PWA não tem acesso confiável ao hostname, nome real, serial ou MAC do aparelho. Não prometer obtenção automática desses dados. Usar ID persistente emitido pelo servidor e nome sugerido com informações de plataforma/modelo apenas quando disponíveis; fallback Tablet + identificador curto; permitir apelido administrativo opcional. Metadados não são credenciais.
- Novo terminal pode ser criado sem nome manual, com código de pareamento existente; no consumo do código, registrar metadados mínimos sanitizados e nome sugerido, sem sobrescrever apelido explícito. Preservar cookie HttpOnly/Secure, código único, escopo de filial e revogação. Não usar fingerprint invasivo.
- Remover seleção de mesa do cadastro e edição; mesa atual é derivada da sessão, não do cadastro. Ajustar textos e contratos; manter compatibilidade de leitura temporária se necessária.
- Migrar terminais legados sem apagar histórico, credenciais ou pedidos. Desativar bypass FixedTableId no servidor; definir transição segura para sessões/comandas em andamento (não fechar conta nem atribuir atendente fictício; exigir autorização para novas operações quando não houver sessão válida). Garantir que pedidos/chamados usem sessão ativa, mesa e comanda autorizadas, sem confiar em IDs enviados pelo cliente.
- Aceite: mesmo tablet em mesas diferentes, pareamento preservado após atualização, nenhuma operação de consumidor sem autorização, fechamento libera terminal, concorrência e reenvio não duplicam comanda.

## Fase 9.9.4 — Atendentes e segurança do PIN

- Reutilizar usuários/funcionários e permissões existentes; tornar cadastro de atendentes e ação de PIN fáceis de localizar. Não criar cadastro paralelo. Gerar PIN aleatório de seis dígitos com CSPRNG, garantir unicidade no escopo compatível com lookup, exibir uma vez ao administrador autorizado, permitir redefinir/revogar; nunca retornar PIN/hash em listagem ou logs.
- Substituir lookup SHA-256 simples por HMAC com segredo local protegido, preservado em backup/atualização; manter Argon2id para verificação. Planejar migração explícita: não é possível derivar HMAC do PIN original a partir do hash existente; exigir redefinição ou migração autenticada na próxima apresentação válida, com prazo de transição definido. Não invalidar PINs silenciosamente.
- Verificar rate limit por terminal e IP, persistência de falhas mesmo com rollback, autorização por filial e função, auditoria sem segredos. Mascarar PIN na interface e limpar após uso.
- Expiração diária é proposta, não decisão aprovada. Inicialmente manter PIN revogável sem expiração diária obrigatória; documentar opção futura de validade por turno/dia comercial e impacto operacional. Não interromper sessões ativas à meia-noite.
- Aceite: PIN válido, incorreto, revogado, usuário inativo/sem autorização, outra filial, limite de tentativas, mesa inválida, troca de mesa, pagamento e concorrência.

## Fase 9.9.5 — Cadastro administrativo de clientes

- Inspecionar CRUD existente e completar superfície VCL com grid, busca por nome/CPF/telefone, cadastro/edição modal, status ativo e endereços conforme modelo existente. Reutilizar API, regras, permissões e CustomerPicker quando pertinente; sem acesso direto ao banco.
- Normalizar CPF, validar dígitos verificadores e impedir duplicidade por empresa quando aplicável; verificar regras existentes antes de migration e tratar duplicidades históricas sem exclusão automática. Preservar clientes sem CPF e conta-corrente/fiado.
- Aceite: criar, consultar, editar, inativar e pesquisar; isolamento por empresa; validação de CPF e duplicidade; dados anteriores intactos.

## Fase 9.9.6 — CPF na abertura do atendimento pelo tablet

- Após autorização do garçom e mesa, apresentar etapa opcional de identificação antes do cardápio, com CPF e Continuar sem CPF. Não exigir que o garçom conheça CPF; não pedir novamente em reenvio/reload de atendimento já identificado.
- Criar/complementar endpoint específico do tablet, autenticado pelo cookie e sessão ativa, CSRF e HTTPS; validar CPF no servidor, localizar cliente na empresa da sessão e associar orders.customer_id transacionalmente. Não expor cadastro completo, nome, saldo, endereço ou existência de CPF a consultas arbitrárias; limitar tentativas. Não enviar CPF em URL, logs, analytics, cache/service worker ou armazenamento local.
- CPF desconhecido: proposta de coletar nome mínimo opcional/necessário conforme regras atuais e confirmação explícita para cadastro; não inventar nome nem criar cliente sem consentimento. Se não houver cadastro ou cliente não quiser, permitir seguir sem identificação. Confirmar UX com responsável antes de implementar cadastro pelo tablet.
- Não substituir cliente já associado a uma comanda sem autorização administrativa; preservar fiado e regras fiscais (CPF de CRM não equivale automaticamente a CPF na nota). Informar finalidade, minimizar dados e não presumir consentimento para marketing.
- Aceite: CPF válido existente, inválido, desconhecido, pular, duplicidade concorrente, reload, tentativa de outra empresa/comanda, fechamento e novo atendimento sem dados anteriores.

## Fase 9.9.7 — Exclusão definitiva nos cadastros administrativos

- Inventariar cadastros, CRUD genérico, rotas DELETE, permissões e FKs existentes. Abranger terminais, mesas, salões, produtos, categorias, clientes, atendentes e demais cadastros elegíveis; documentar exceções.
- Manter Inativar/Reativar e acrescentar Excluir, com ícone e confirmação explícita identificando o registro e a irreversibilidade. Disponibilizar no menu de contexto e nas ações administrativas, respeitando permissões.
- Exclusão física de registros ativos ou inativos somente sem dependências de negócio ou histórico que exijam preservação. Validar no servidor em transação, com constraints do Firebird como última defesa. Não excluir em cascata pedidos, pagamentos, documentos fiscais, auditoria ou histórico; não remover vínculos para contornar restrições.
- Para registro referenciado, retornar conflito 409 com motivo compreensível e oferecer inativação, sem executá-la automaticamente. Não excluir terminal com atendimento ativo; preservar histórico e revogar credencial de terminal elegível na mesma transação. Proteger usuários essenciais e último administrador.
- Reutilizar CRUD, API e arquitetura existentes, sem acesso direto ao banco pelo Desktop. Auditar exclusões, minimizar dados pessoais e preservar isolamento por empresa/filial e concorrência.
- Aceite: excluir registro ativo ou inativo sem dependências; cancelar confirmação; impedir exclusão de registro referenciado, de outra empresa/filial ou sem permissão; verificar concorrência, histórico intacto e atualização do grid. Testes direcionados por recurso.
- Na fase 9.9.2 preparar menu de terminais para essa ação, sem habilitar exclusão antes do suporte seguro no servidor. Integrar a exclusão nesta mesma entrega, na ordem técnica apropriada.

## Entrega integrada e controle de escopo

Implementar todas as subfases 9.9.1 a 9.9.7 em uma única missão contínua. A numeração organiza dependências técnicas, não constitui pontos de parada ou aprovação. Não aguardar homologação intermediária. Resolver dependências na ordem apropriada, incluindo segurança do PIN antes de liberar o novo fluxo de atendimento. Manter checklist de progresso e commits coerentes, sem publicar versões intermediárias.

Decisões operacionais para esta entrega: PIN revogável sem expiração diária obrigatória; CPF desconhecido permite continuar sem identificação, sem criar cadastro fictício; terminais legados preservam pareamento, histórico e comandas, exigindo autorização válida para novas operações. Registrar limitações e decisões, sem ampliar escopo para CRM ou outras funcionalidades futuras.

Executar testes direcionados durante o desenvolvimento e validação integrada dos fluxos afetados ao final. Migrations novas e compatíveis, backup e validação sobre cópia; nunca alterar migrations aplicadas ou banco real sem autorização. Realizar um único build oficial de distribuição ao final, gerar Setup, publicar artefatos e manifesto somente após validação, preservando versão anterior e dados. Não executar regressão Full, benchmarks, subagentes ou refatorações alheias sem autorização. Corrigir falhas relacionadas à missão antes da entrega; não declarar sucesso fictício. Se houver bloqueio real, continuar tarefas independentes e relatar o impedimento. Homologação física final permanece com responsável/cliente.

## Decisões pendentes

- Expiração diária/por turno do PIN (não obrigatória nesta proposta).
- Cadastro mínimo de CPF desconhecido no tablet e confirmação de finalidade.
- Estratégia de transição de PINs legados e sessões fixas em andamento, antes de publicar as subfases 9.9.3/4.
- Numeração 9.9.x é proposta de planejamento, independente do VERSION de distribuição.
