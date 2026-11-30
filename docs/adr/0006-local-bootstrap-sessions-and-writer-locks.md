# ADR-0006: bootstrap local, sessões opacas e reservas de escrita SQLite

- **Status:** aceito para o primeiro incremento funcional de autenticação.
- **Data:** 2026-11-28
- **Origem:** diretrizes 3.1 e aprovações explícitas de sessão/recuperação/CNPJ.

## Decisão

Bootstrap e recuperação do administrador inicial são comandos locais de console.
Não criar endpoint de bootstrap, senha padrão ou argumento contendo senha.
Exigir frase de confirmação, senha repetida e entrada sem eco no console.
A permissão Windows de escrita sobre o banco é o limite de confiança da manutenção
local; não alegar defesa contra quem pode alterar o próprio banco diretamente.

Criar usuário, perfil inicial sem permissões de módulos ausentes, vínculo de
instalação, guarda única e auditoria numa transação. Duas tentativas concorrentes
produzem somente um administrador. O nome do perfil não implica bypass.

Login ASCII de 3–80 posições (letras, números, ponto, underscore e hífen), com
normalização ASCII de caixa. Senhas novas: 15 caracteres a 1024 bytes UTF-8,
sem trim nem composição artificial. Armazenar somente Argon2id PHC.

Sessões aleatórias de 256 bits, somente SHA-256 do token no banco. A cada
requisição reler sessão/usuário ativo, conferir limites e atualizar último uso
sem renovar o limite absoluto. Revogar uma sessão existente rejeitada por
expiração, impedindo ressurreição por ajuste de relógio/configuração. Logout
revoga a própria sessão; consulta da própria identidade é autorizada por essa
propriedade, não uma listagem geral de usuários.

Valores aprovados: 8h absoluta, 30min ociosa; cinco falhas por identidade/origem
em 15min, espera de 15min. Origem vem do socket, não de X-Forwarded-For. Identidade
desconhecida executa verificação de hash dummy e recebe o mesmo erro genérico.
A configuração pode reduzir os limites de sessão sem exceder os aprovados.
Limitar o binding a dois cálculos Argon2 simultâneos; sobrecarga é erro temporário.

Auditar sucesso, negação e limitação sem corpos ou segredos. Console não fabrica
ator autenticado: ator nulo e recurso alvo identificado. Persistir alteração e
auditoria na mesma transação. Logs HTTP genéricos registram request ID e classe,
sem mensagens de provedores que possam incluir valores de parâmetros.

A recuperação inicial redefine somente a conta original, a reativa, revoga suas
sessões e limpa sua limitação loopback. Gestão de outros administradores e
redefinição por administrador autenticado pertencem à próxima fatia de usuários.

## Concorrência e durabilidade

Os testes de dois processos encontraram corrida de diretório e upgrade deferred.
Aceitar criação concorrente de diretório somente quando a existência do diretório
alvo for verificada; propagar demais falhas IO.

Usar FireDAC `TxOptions.Isolation=xiSnapshot`, que no SQLite instalado emite
**BEGIN IMMEDIATE**, reservando o escritor antes da leitura. Ativar
`UpdateOptions.LockWait=True`: o driver substitui BusyTimeout por zero sem essa
opção. Manter BusyTimeout 5s, journal DELETE e synchronous FULL explícitos.
Preservar a arquitetura local, sem mutex ou coordenador distribuído.

Isso serializa escritores e pode reduzir throughput. No login, o hash ocorre
dentro da operação serializada para contagem/bloqueio/consumo atômicos.
O escopo é instalação local e exige medição na homologação.

## HTTP e interface

Indy somente em 127.0.0.1: POST /v1/sessions e GET/DELETE /v1/sessions/current,
além de health. Sem integração browser/CORS nesta fatia. Rejeitar Origin em
sessão, Host inesperado e conteúdo não JSON. Não aceitar Basic. Limitar cabeçalhos,
conexões e corpo (16 KiB), recusando chunked/overrides antes de ler o corpo.
Erros do protocolo Indy anteriores ao adaptador podem manter seu formato nativo.

O novo frame VCL usa cliente tipado assíncrono e token apenas em memória.
O logout offline descarta o token local e informa que a revogação não foi confirmada.
Fechar o processo descarta memória; a sessão no servidor continua sujeita a
revogação/expiração, sem promessa de detectar encerramento abrupto do cliente.
Não há SQL, hash de senha ou dependência criptográfica nativa no desktop.

## Migrações

002: identidade, guarda, tentativas, sessões, auditoria e estrutura RBAC sem poderes
comerciais. 003: CNPJ único, inclusive inativos/empresas distintas; nulos permitidos.
Duplicidade legada bloqueia upgrade, sem deduplicação silenciosa.

## Revisões

- **2026-11-29 — rede local e banco (ADR-0015/0016).** A API deixa de ser exclusivamente
  `127.0.0.1`: binding, porta, hosts permitidos e origens de navegador são configuráveis
  (`RhemAliceFood.Server.ini` ou `RHEMALICE_FOOD_*`). Loopback continua o padrão de
  desenvolvimento; o modo rede local (`Bind=0.0.0.0`) exige `AllowedHosts` e, em
  produção, HTTPS por reverse proxy (`TrustProxy=true`). O Host é sempre validado.
  Navegadores só passam com `Origin` igual à própria origem (React publicado pelo servidor)
  ou listado em `AllowedOrigins`. As reservas de escrita SQLite foram substituídas pelo
  Firebird; `Authenticate` não usa mais o lock global e grava `last_used_at` no máximo a
  cada 60 s (decisão do responsável). Login, logout, recuperação e bloqueio de tentativas
  permanecem como descritos acima.
