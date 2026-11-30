# ADR-0016: Firebird 5 Embedded como banco do servidor

- **Status:** aceito (decisão do responsável, 2026-11-29)
- **Substitui:** SQLite (ADR-0002/0006 na parte de engine, journal e locks).
- **Dependência:** Firebird 5.0.4.1812 Win32 (zip oficial, SHA-256 fixado em
  `dependencies/firebird.lock.json`), IDPL/IPL; `scripts/prepare-firebird.ps1`.

## Contexto

Medição com 32 clientes simultâneos (banco temporário): o SQLite ficou em ~32 req/s, com
`SQLITE_BUSY` virando 500 (WAL: ~49 req/s, ainda com erros). O motivo principal era o
desenho: toda requisição autenticada escrevia sob um lock global (`identity_lock`). O
responsável aprovou (1) autenticar sem o lock global, (2) gravar `last_used_at` no máximo a
cada 60 s e (3) trocar o banco por um com concorrência real, sem instalação nem manutenção.

## Decisão

- **Firebird Embedded**: `fbclient.dll` + `plugins\engine13.dll` em `<exe>\firebird`, com o
  `firebird.conf` do projeto (`Providers = Engine13`, `ServerMode = SuperClassic`). Sem
  serviço, porta ou senha. O servidor e o AdminTool abrem o mesmo arquivo ao mesmo tempo.
  Só a API acessa o banco (`<DataDir>\rhemalice-food.fdb`).
- Transações **READ COMMITTED** (read consistency) com espera de lock; MVCC sem bloqueio
  leitor × escritor. Login, recuperação e logout continuam serializados por `identity_lock`.
- **Trysil** com o driver FirebirdSQL: entidades mantêm a coluna técnica `rowid`, agora
  real e preenchida pelo gerador `seq_<tabela>`; UUID continua a chave de negócio.
- **Esquema**: baseline Firebird equivalente às migrações 001–006 (tipos, FKs compostas,
  unicidades parciais e sem distinção de caixa via índices `COMPUTED BY`, CHECKs, gatilho de
  sobreposição de preços com `EXCEPTION price_overlap`, centavos em `BIGINT`).
  `position` e `value` são reservadas: aparecem como `"POSITION"`/`"VALUE"`.
- **Migrações**: no Firebird a DDL só é visível após o COMMIT, então cada instrução roda
  em autocommit e a versão entra no histórico ao fim; um lock de arquivo
  (`<banco>.migrate.lock`) serializa processos. Uma migração que falha não é registrada e
  o erro interrompe a inicialização; versões anteriores já concluídas permanecem.
- **Dados existentes**: `AdminTool import-sqlite [arquivo]` copia o banco SQLite anterior
  para um Firebird vazio numa transação; o SQLite é aberto só para leitura e preservado.

## Consequências

- Resultado medido (mesma carga): nenhuma requisição falha; recursos estabilizam
  (`scripts/test-server-infra.py`).
- Precisão da expiração por inatividade: até 60 s (`SessionTouchSeconds`).
- Testes Python usam `RhemAliceFood.DbProbe.exe` (somente teste) porque o fbclient é Win32.
- Backup: `firebird\gbak.exe -b <banco> <arquivo.fbk>` ou cópia com o serviço parado.
- Linux/Docker: o mesmo esquema roda no Firebird Embedded para Linux (`libfbclient.so`).
