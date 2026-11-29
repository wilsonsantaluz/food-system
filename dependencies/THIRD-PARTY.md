# Dependências nativas

## libsodium

- Fonte oficial: https://github.com/jedisct1/libsodium
- Versão/commit: `libsodium.lock.json` (1.0.22, commit fixado).
- Licença principal: ISC, cópia integral em `libsodium-LICENSE.txt`.
- Argon2 incorporado: CC0 1.0, conforme cabeçalhos do diretório
  `src/libsodium/crypto_pwhash/argon2` no fonte fixado.
  https://creativecommons.org/publicdomain/zero/1.0/
- Documentação primária: https://doc.libsodium.org/installation e
  https://doc.libsodium.org/password_hashing/default_phf

A biblioteca é compilada localmente como DLL Win32 ReleaseDLL/v143. Fonte,
binários e manifesto SHA-256 local ficam somente em `build/`; não são versionados.
`scripts/prepare-sodium.ps1` verifica origem, commit e alterações rastreadas antes
de compilar, copia DLL e licença para a saída e registra versão/arquitetura/hash.
Distribuir a licença junto ao binário. Não carregar DLL por busca no PATH ou CWD.

O runtime exige a versão qualificada e exports esperados. Atualizar a biblioteca
exige revisar o lock, recompilar, repetir os testes/vetor e medir parâmetros.
O hash local do build registra o artefato; não é assinatura de distribuição nem
substitui a proteção do diretório de instalação por permissões do Windows.

Não há fallback para algoritmo alternativo nem download em runtime. A preparação
inicial precisa do fonte/cache e do MSBuild/VC instalado; execução posterior é local.

## Trysil (ORM)

- Fonte oficial: https://github.com/davidlastrucci/Trysil
- Versão/commit: `trysil.lock.json` (v2.1.0, commit fixado).
- Licença: BSD-3-Clause. `scripts/prepare-trysil.ps1` copia a licença para
  `build\delphi\Trysil-LICENSE.md`; distribuí-la junto ao servidor.
- Compilado a partir do fonte nas units do servidor (sem pacotes nem DLL). Decisão: ADR-0014.
