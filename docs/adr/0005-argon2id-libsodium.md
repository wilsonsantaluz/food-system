# ADR-0005: Argon2id com libsodium Win32 compilada do fonte fixado

- **Status:** aceito após qualificação local; autenticação é a próxima fatia.
- **Data:** 2026-11-28

## Decisão e evidências

Usar a API C mantida da libsodium 1.0.22, sob licença ISC, compilada do commit
oficial fixado em `dependencies/libsodium.lock.json`. Argon2 incorporado tem aviso
CC0 nos fontes. Não foi adicionada biblioteca comercial nem escrita implementação
própria do algoritmo. MSBuild/VC já instalado compila ReleaseDLL/Win32/v143.

O binding da Infrastructure implementa `IPasswordHasher` e `ITokenGenerator`
da Application. Não depende de VCL, não acessa senha em formulário e não altera
o contrato de domínio. Carregar DLL por caminho absoluto da instalação, limitando
a resolução de dependências ao diretório da DLL e System32. Exigir versão/exports
qualificados e `sodium_init`; qualquer falha bloqueia a criptografia.

Selecionar explicitamente `crypto_pwhash_str_alg` com Argon2id v1.3, 64 MiB,
três passagens e paralelismo interno 1, sem depender do algoritmo default.
O formato PHC armazena algoritmo, versão, parâmetros e salt aleatório próprio.
O verificador aceita somente o conjunto medido atual; uma alteração futura de
parâmetros deverá suportar hashes legados de forma explícita e testar migração.

Verificar a compatibilidade pelo vetor público calculado independentemente com
argon2-cffi 25.1.0 no ambiente de ferramentas isolado, além de round-trip, salts
distintos, Unicode sem trim, senha incorreta e entrada malformada. Não são contas
ou credenciais padrão: todas as strings usadas nessa qualificação são fixtures.

No Delphi Win32 desta máquina foram medidos cinco hashes e cinco verificações
em torno de 0,11–0,14 s por operação no primeiro ensaio. O `CryptoProbe` repete
a medição sem imprimir senha/hash/token. Preservar resultados locais em
`build/evidence/phase-3.1-crypto/benchmark.txt`; hardware de implantação precisa
de medição própria e admissão limitada de verificações simultâneas.

Gerar tokens com 32 bytes do RNG da biblioteca e codificar em hexadecimal
(256 bits, 64 caracteres); não usar GUID como token de sessão. A próxima fatia
armazenará somente SHA-256 do token aleatório. SHA-256 aqui não é hash de senha.

Buffers nativos temporários são zerados pelo `sodium_memzero`. Strings gerenciadas
do chamador podem ter cópias fora do controle do binding; não afirmar apagamento
garantido de toda a memória do processo. Não registrar segredos em logs/auditoria.

## Consequências

Preparar a dependência uma vez com `powershell -NoProfile -File scripts/prepare-sodium.ps1`.
O fonte e os artefatos permanecem no diretório de build ignorado. O produto deve
distribuir a DLL qualificada com sua licença, em diretório protegido por ACL Windows.
O manifesto SHA-256 local é registro de proveniência do build, não assinatura.

Os testes criptográficos exigem a DLL preparada e falham quando ela falta.
Não substituir por hash rápido ou algoritmo disponível “para continuar”. A
aplicação cliente nunca recebe o hash de senha; a dependência pertence ao servidor.

Fontes primárias: [instalação](https://doc.libsodium.org/installation),
[API de senha](https://doc.libsodium.org/password_hashing/default_phf) e
[licença](https://github.com/jedisct1/libsodium/blob/05de1ce8088d4281a6264800070baf4ddf17b6a4/LICENSE).
