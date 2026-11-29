# Seguranca — diretrizes e decisoes da Etapa 3

As propostas originais abaixo sao historicas. A direcao de seguranca foi autorizada
por `phase-3-implementation.md`; a tabela a seguir registra as decisoes posteriores.
Uma decisao aprovada nao significa que o mecanismo ja foi implementado ou homologado.

## Aprovacoes do responsavel em 2026-11-28

| Tema | Decisao aprovada | Origem |
|---|---|---|
| Sessao absoluta | 8 horas, configuravel sem renovacao da expiracao absoluta | Resposta explicita nesta conversa |
| Sessao ociosa | 30 minutos; atividade autorizada pode atualizar o instante de uso | Resposta explicita nesta conversa |
| Tentativas | Ate 5 falhas por identidade/origem em 15 minutos; espera de 15 minutos ao atingir limite | Resposta explicita nesta conversa |
| Recuperacao | Local e assistida, por administrador autenticado; perda do ultimo administrador requer ferramenta local com confirmacao explicita e revogacao de sessoes | Resposta explicita nesta conversa |
| Credenciais padrao | Proibidas; sem recuperacao por email nesta etapa | Diretriz e resposta explicita |
| Persistencia de token | Apenas hash no servidor; token bruto somente na memoria do desktop | Diretriz da Etapa 3 |
| Rede | Indy restrito a loopback; nenhum endpoint comercial antes de autenticacao/autorizacao | Diretriz da Etapa 3 |
| CNPJ | Unico na instalacao, inclusive entre empresas e estabelecimentos inativos | Resposta explicita nesta conversa; migracao 003 |

O mecanismo de recuperacao sera documentado e testado antes de habilitacao. Nenhum
prazo de retencao de auditoria foi aprovado: nao apagar automaticamente evidencias.
Producao depende da definicao de retencao, operacao e protecao dos arquivos locais.

## Validacao criptografica concluida para o ambiente de desenvolvimento

Candidato: libsodium, Argon2id explicito (nao algoritmo default sujeito a mudanca).
A documentacao oficial confirma API C e builds Win32; a licenca do repositorio e ISC.
Compatibilidade Delphi Win32, fonte fixado, vetor independente e medicoes locais
foram concluidos no incremento `phase-3.1-crypto-report.md`, conforme ADR-0005.
Usar Argon2id v19, 64 MiB, tres passagens, paralelismo 1; custo observado da ordem
de 0,1s por operacao neste hardware, sujeito a nova medicao na implantacao.
Nao substituir por hash rapido se a biblioteca falhar. O incremento posterior
de bootstrap/sessoes usa essa base; o relatorio distingue autenticacao implementada
dos modulos RBAC/comerciais ainda pendentes.

Fontes primarias: [instalacao](https://doc.libsodium.org/installation),
[hash de senha](https://doc.libsodium.org/password_hashing/default_phf) e
[licenca](https://github.com/jedisct1/libsodium/blob/master/LICENSE).

## Propostas originais e pontos a refinar

## Limites e ameacas a considerar

Hoje o Indy escuta exclusivamente em 127.0.0.1. Um processo local ainda pode
acessar essa porta; loopback nao identifica nem autoriza usuarios. Avaliar
uso indevido por outros processos, navegadores, usuarios do terminal,
credenciais roubadas, alteracao do banco e acesso cruzado entre filiais.
Nao abrir 0.0.0.0 nem acesso por tablet antes de aprovar TLS, autenticacao,
autorizacao e operacao da rede. O frontend atual e demonstracao sem API.

## Propostas para decisao

- Credenciais: escolher biblioteca mantida e compativel com Delphi para hash
  moderno de senha, tendo Argon2id como candidato. Validar licenca, distribuicao,
  parametros medidos no hardware alvo e atualizacao de hashes. Usar salt unico;
  nunca armazenar senha reversivel, em texto puro ou somente SHA-256.
- Sessoes: considerar identificador opaco aleatorio, estado revogavel no servidor,
  expiracao por inatividade e absoluta. Definir duracoes, logout, recuperacao,
  limite de tentativas e resposta a comprometimento com o negocio.
- Navegador: avaliar cookie Secure/HttpOnly/SameSite sob HTTPS, protecao CSRF,
  origem permitida e CORS restrito. Nao usar localStorage para credenciais.
  A unica preferencia local atual e a escolha de tema.
- Autorizacao: negar por padrao e conferir permissao no servico de aplicacao
  a cada operacao. Nomes e poderes de perfis aguardam validacao; nao presumir
  que caixa, gerente ou administrador tenham permissoes especificas.
- Isolamento: estabelecer vinculo empresa/filial/usuario e contexto autenticado
  antes de implementar repositorios. Nao confiar em filial enviada pelo cliente.
  Definir testes negativos de acesso cruzado antes dos endpoints comerciais.
- Auditoria: definir eventos, autoria, terminal, filial, instante UTC, resultado
  e identificador de requisicao; aprovar acesso, retencao e protecao contra alteracao.
  Nunca registrar senhas, cookies, tokens ou corpos completos indiscriminadamente.
- Operacao: aprovar permissoes de arquivo, backup/restauracao, atualizacoes,
  retencao e responsabilidade sobre certificados e acesso remoto.

## Bloqueios para implementacao funcional

Precisam de resposta: identificacao do usuario por empresa/filial, perfis e matriz
de permissoes, politica de senhas/recuperacao, sessoes simultaneas, expiracao,
operacao offline, dados auditaveis, retencao e ambiente de implantacao/TLS.
Essas decisoes e os contratos da API devem ser aprovados antes dos endpoints.

Erros HTTP atuais retornam codigo generico e request ID. Excecoes tratadas no
adaptador registram classe/mensagem no stderr com esse ID. Isso nao constitui
uma trilha de auditoria persistida; o coletor e a politica de retencao sao pendentes.
