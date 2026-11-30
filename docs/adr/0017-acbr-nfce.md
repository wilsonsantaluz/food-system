# ADR-0017: ACBr (revisão SVN fixada) como provider fiscal da NFC-e

- **Status:** aceito (decisões F1–F8 do plano fiscal, 2026-11-30)
- **Dependência:** ACBr trunk2, revisão SVN **49437**, LGPL-2.1
  (`dependencies/acbr.lock.json`, `scripts/prepare-acbr.py`).
- **Substitui:** o ACBr 0.9.0a + OpenSSL 1.0 do nfeserver (obsoletos).

## Decisão

- A emissão fiscal usa o **ACBrNFe** (modelo 65, layout 4.00) atrás da interface
  `IFiscalProvider` (Application). A implementação fica em
  `Infrastructure/Fiscal/RhemAliceFood.Infrastructure.Fiscal.Acbr.pas`; os testes de unidade
  podem usar um provider falso.
- **Criptografia nativa do Windows** (`SSLLib = libWinCrypt`: WinCrypt + WinHTTP + MSXML).
  Não há OpenSSL nem libxmlsec no pacote.
- **Origem e versão fixas.** O repositório oficial do ACBr é SVN (SourceForge). O SVN publica
  cada arquivo por HTTP, e o caminho `!svn/bc/<revisão>/` devolve o conteúdo exato de uma
  revisão. O `prepare-acbr.py` baixa só as pastas listadas no lock para `build\deps\acbr`
  (não versionado) e confere o SHA-256 da árvore (`tree_sha256`). Não é preciso instalar um
  cliente SVN. O espelho do GitHub (`frones/ACBr`) não é oficial e estava parado desde
  agosto de 2025, então foi descartado.
- Para mudar de revisão, altere `revision` e rode `python scripts\prepare-acbr.py --update-lock`.
  Depois, compile e rode os testes. A regra é a mesma dos outros locks.
- Os **schemas XSD** da NF-e (`Exemplos/ACBrDFe/Schemas/NFe`) vão para
  `<saída>\fiscal\schemas\NFe`. O ACBr exige os schemas até para consultar o status.
- **Segredos.** O certificado A1, a senha e o CSC saem do banco cifrados (DPAPI) e são
  decifrados só em memória, depois do commit da transação. O PFX vai ao ACBr por `DadosPFX`:
  não é gravado em disco nem instalado no repositório do Windows. A memória é zerada ao
  terminar. O ACBr não salva arquivos (`Salvar = False`).
- **Rede fora da transação** (ADR-0013). Cada chamada cria o próprio componente ACBr e
  inicializa COM na thread (`CoInitializeEx`), porque as threads do HTTP.sys não vêm com COM.
- **Erros.** Falha da SEFAZ, de TLS ou de tempo resulta em `502 fiscal_provider_unavailable`.
  O detalhe técnico (até 400 caracteres) vai só para o log do servidor, com o `request_id`.

## Consequências

- Primeira rota: `GET /v1/establishments/{id}/fiscal/status` (status do serviço da SEFAZ da
  UF da filial, permissão `fiscal.read`). Com certificado autoassinado, a homologação de
  SP responde HTTP 403, que é o esperado. Validar de ponta a ponta exige certificado A1
  ICP-Brasil e CSC de homologação.
- O ACBr compila junto com o servidor, que fica com cerca de 10 MB. O primeiro preparo
  baixa cerca de 590 arquivos (aproximadamente 20 MB).
- LGPL: o fonte do ACBr usado é público e está identificado pela revisão no lock. Os
  avisos estão em `dependencies/THIRD-PARTY.md`.
