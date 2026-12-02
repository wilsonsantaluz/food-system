# Release 0.9.16 — Fase 9.9 (configuração de dispositivos, terminais móveis, PIN, clientes, CPF e exclusão)

## Entregas

- **9.9.1** — Ação **Configurar celulares e tablets** em Salão e mesas › Terminais. O modal
  (antigo "Rede e tablets") usa o QR principal em **HTTP `/setup`**, com URL copiável, instrução de
  Wi-Fi e impressão digital SHA-256 da CA; o QR da CA e o diagnóstico continuam como opções
  secundárias. Nada é reinstalado e o navegador não abre sozinho.
- **9.9.2** — Terminais com o grid em área principal; cadastro/edição e pareamento em modais
  independentes, menu de contexto com Editar/Parear/Revogar/Ativar/Inativar/Excluir. ETag,
  conflitos e tratamento de erro preservados.
- **9.9.3** — Terminal móvel sem mesa no cadastro: identificador persistente do servidor, nome
  sugerido por plataforma/modelo (fallback `Tablet XXXX`), apelido opcional, metadados mínimos no
  pareamento (sem sobrescrever apelido) e mesa derivada exclusivamente da sessão iniciada pelo
  garçom. O bypass por `FixedTableId` foi desativado; terminais legados mantêm credencial e
  histórico, mas novas operações exigem sessão válida.
- **9.9.4** — PIN de seis dígitos gerado com CSPRNG no servidor e exibido uma única vez; busca por
  HMAC-SHA256 com segredo local protegido por DPAPI (`dados\secrets\pin_hmac.key`), Argon2id para
  verificação e migração autenticada do lookup SHA-256 na primeira apresentação válida. Falhas de
  atendimento/pareamento são persistidas; limite por IP; PIN revogável sem expiração diária.
- **9.9.5** — Cadastro administrativo de clientes (modal no Catálogo) com pesquisa por
  nome/CPF/telefone, criação/edição, situação, limite de fiado e endereços. CPF/CNPJ só com
  dígitos, validado e único por empresa; clientes sem CPF e a conta-corrente são preservados.
- **9.9.6** — Etapa opcional de CPF no tablet depois do PIN do garçom e antes do cardápio, com
  **Continuar sem CPF**. Endpoint autenticado pelo cookie do terminal + sessão ativa + CSRF/HTTPS;
  CPF só no corpo, validação no servidor, associação transacional de `orders.customer_id` e
  decisão registrada para não repetir a pergunta. CPF desconhecido segue sem cadastro fictício.
- **9.9.7** — Exclusão definitiva nos cadastros declarativos (produtos, categorias, unidades,
  cardápios, preços, ambientes, mesas, clientes, endereços etc.), terminais e usuários. Exige
  confirmação explícita e If-Match; dependências retornam **409 `record_in_use`** sem cascata;
  terminal com atendimento ativo e último administrador são protegidos; exclusões auditadas.

## Migração

- Migração 023 (compatível, sem alterar as anteriores): `users.pin_hmac`, metadados do terminal e
  `table_attendance_sessions.customer_skipped_at`.

## Limitações conhecidas

- O segredo HMAC é protegido por DPAPI da máquina. Restaurar o banco em **outra** máquina exige
  redefinir os PINs; o backup/atualização na mesma máquina preserva o segredo.
- A homologação física dos fluxos de tablet (CPF, troca de mesa e exclusão) permanece com o
  responsável do produto.
