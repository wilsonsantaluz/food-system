# Proposta de seguranca — pendente de aprovacao

Este documento e proposta de refinamento, nao autenticacao implementada.
Nenhuma rota de negocio ou tabela de usuarios foi adicionada.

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
