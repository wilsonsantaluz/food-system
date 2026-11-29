# ADR-0002: conexoes SQLite por unidade de trabalho e migracoes incorporadas

- **Status:** Aceito para infraestrutura da fase 2
- **Data:** 2026-11-28

## Contexto

SQLite/FireDAC ja foi escolhido. O modelo comercial continua sem aprovacao.
Precisamos iniciar e verificar a infraestrutura sem criar cadastros definitivos,
sem compartilhar conexoes entre threads e sem depender da internet.

## Decisao

- `IUnitOfWork` na Application expoe somente inicio, commit e rollback.
  A implementacao Infrastructure possui uma conexao FireDAC por instancia.
  Futuros repositorios recebem essa conexao por injecao; Domain e UI nao recebem FireDAC.
- Usar SQLite estaticamente vinculado pelo FireDAC instalado. Nao distribuir DLL
  baixada nem introduzir dependencia comercial adicional.
- O padrao de dados e `%LOCALAPPDATA%\RhemAliceFood\rhemalice-food.sqlite3`.
  `RHEMALICE_FOOD_DATA_DIR` substitui o diretorio por caminho absoluto. A identidade
  Windows que executa o processo determina o perfil; servicos devem configurar
  explicitamente o diretorio e suas permissoes.
- Inicializar o banco antes de abrir o listener Indy. Falhas abortam a inicializacao
  com codigo de saida 1; `/health` continua sendo somente liveness do processo.
- O executor recebe scripts como listas ordenadas de instrucoes SQL incorporadas
  em registros Delphi `TMigration` (versao positiva e nome numerado). Isso evita
  busca de arquivos relativa ao executavel e alteracao acidental do SQL instalado.
  Cada item e uma instrucao; nao aceita delimitadores de ferramentas SQL.
- `schema_migrations` registra versao, nome, SHA-256 e instante UTC. O checksum
  inclui versao, nome e texto exato das instrucoes, com comprimentos delimitados.
  Migracoes aplicadas sao imutaveis; mudar esquema exige nova versao.
- Validar todo o historico antes de aplicar pendencias. Rejeitar versoes duplicadas,
  fora de ordem, divergentes ou desconhecidas (incluindo downgrade).
  Aplicar o lote pendente e seu historico numa unica transacao, com rollback
  integral em caso de falha. Rodar somente na inicializacao, antes de requisicoes.
- Scripts sao codigo confiavel revisado. Nao podem conter controle de transacao,
  `VACUUM`, `ATTACH` ou operacoes externas a transacao SQLite. Concorrencia entre
  instancias pode produzir erro de bloqueio; nao ha coordenador distribuido.

## Consequencias e limites

Nao ha migracoes comerciais em producao: o servidor cria somente o historico.
Os scripts numerados 001 e 002 dos testes criam fixtures descartaveis. Arquivos
SQL externos e uma ferramenta de administracao podem ser adicionados por decisao
posterior se a implantacao precisar deles. Nao ha repositorio comercial nem
conversao monetaria implementados: aguardam os contratos e regras aprovados.

Conexoes desfazem trabalho nao confirmado ao destruir a unidade de trabalho.
Chaves estrangeiras sao habilitadas em cada conexao, bloqueios aguardam ate 5s.
Nao ha promessa de backup, criptografia de disco ou recuperacao de desastre.
Permissoes de filesystem, backup e operacao em multiplos processos precisam
de validacao na implantacao. Nao colocar bancos, logs ou dados reais no Git.

## Revisoes

- **2026-11-29 — ADR-0013:** a posse da conexao passa ao `TPersistenceContext`
  (um por requisicao); `IUnitOfWork` permanece como interface de controle
  transacional desse contexto. Continuam validos: conexoes nao compartilhadas entre
  threads, rollback ao destruir, `foreign_keys=ON`, espera de 5 s, migracoes
  imutaveis com checksum. ADR-0012 move a injecao da conexao para o Composition Root.
