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

## Horse (framework REST)

- Fonte oficial: https://github.com/HashLoad/horse
- Versão/commit: `horse.lock.json` (3.3.16, commit fixado). Licença: MIT.
- `scripts/prepare-horse.ps1` clona em `build\deps\horse` e copia a licença para a saída
  (`Horse-LICENSE.txt`). Compilado do fonte; provider HTTP.sys embutido (sem DLL). ADR-0015.

## ACBr (emissão fiscal NFC-e)

- Fonte oficial: https://svn.code.sf.net/p/acbr/code/trunk2 (Projeto ACBr). Licença: LGPL-2.1.
- Revisão e hash da árvore: `acbr.lock.json` (r49437). Só as pastas do lock são usadas.
- `scripts/prepare-acbr.py` baixa por HTTP a revisão fixada para `build\deps\acbr`. Não
  instala cliente SVN. O código entra compilado no servidor, sem DLL. Os schemas XSD da NF-e
  vão para `<saída>\fiscal\schemas\NFe`. ADR-0017.

## Firebird 5 Embedded (banco)

- Fonte oficial: https://github.com/FirebirdSQL/firebird/releases (zip Win32 oficial).
- Versão e SHA-256: `firebird.lock.json` (5.0.4.1812). Licenças: IDPL 1.0 e IPL 1.0
  (`IDPLicense.txt`/`IPLicense.txt`, distribuídas na pasta `firebird`).
- `scripts/prepare-firebird.ps1` baixa e confere o hash; o build copia o runtime para
  `<saída>\firebird` com `dependencies\firebird.conf`. Sem instalação nem serviço. ADR-0016.
