# Release 0.9.8 — elevação do Setup

**Problema posterior identificado na abertura visual:** o recurso da 0.9.8 não
embute `Glow`, e a chamada de seleção de estilo mostra `Style 'Glow' not found`.
A [release 0.9.9](release-0.9.9.md) inclui o estilo e mantém fallback nativo sem
mensagem modal, validado com abertura real da GUI com e sem o estilo.

O log real do cliente (`setup-2026-12-01.log.txt`, 15:47) mostra que o download e a
assinatura da 0.9.7 foram aceitos, mas `install-server.ps1` recusou executar sem
administrador. A falha ocorreu antes da instalação do serviço e da carga do banco.

## Causa e correção

O EXE publicado da 0.9.7 contém `requestedExecutionLevel=asInvoker`, embora o
manifesto XML do projeto declare `requireAdministrator`. O compilador resolveu
`RhemAliceFood.Setup.res` na pasta dos fontes, onde havia um recurso antigo
gerado pela IDE (com o manifesto padrão). O recurso correto produzido em
`build/release097` tinha o mesmo nome e não foi selecionado.

O build por script agora usa um nome exclusivo, `RhemAliceFood.Setup.Manifest.res`,
selecionado pelo define `RHEMALICE_SETUP_SCRIPT_BUILD`. O projeto da IDE também
passa a usar `setup\RhemAliceFood.Setup.manifest`, em vez do manifesto padrão do Delphi.
Não há mudança no servidor, nas migrações ou nos dados do cliente.

Build e publicação executam `scripts/test-setup-manifest.py` sobre o **EXE real**:
o verificador lê o recurso PE `RT_MANIFEST`, ID 1, e exige
`requireAdministrator` com `uiAccess=false`. Um EXE com `asInvoker` é recusado
antes da geração dos artefatos assinados.

O Windows usa essa declaração para solicitar consentimento ou credenciais de
administrador ao abrir o aplicativo pelo Explorer. Referência:
[manifestos de aplicativos Microsoft](https://learn.microsoft.com/en-us/windows/win32/sbscs/application-manifests).

## Validação e limites

- Reprodução: verificador recusou o EXE publicado 0.9.7; seu manifesto embutido
  foi inspecionado e contém `asInvoker`.
- Compilação nova, mantendo o recurso antigo da IDE no lugar: EXE 0.9.8 contém
  `requireAdministrator` e passou no verificador.
- `publish-release.ps1` com o build antigo foi recusado antes da publicação.
- `scripts\test-delphi.cmd` em `build\release098`: 120 testes de núcleo e 39 de Desktop passaram.
- `scripts/test-release.py` com o novo build: validação de assinatura, adulteração,
  download e extração pelo Setup real, além da recusa de sobrescrita: 7 testes passaram.
- `npm test` e `npm run build` em `src/web`: 74 testes e build passaram.
- Setup baixado pela URL pública oficial: SHA-256 e manifesto de administrador
  conferidos; `--verify-only` retornou `version=0.9.8` e `result=ok`, validando
  assinatura, downloads e extração. O Setup dentro do ZIP também foi verificado
  e contém `requireAdministrator`. Log: `build/verify-public098/verify.log`.
- A máquina de desenvolvimento tem **UAC desativado (`EnableLUA=0`)**. Não foi
  alterada essa configuração. A apresentação visual do consentimento UAC e o
  fluxo completo em uma máquina com UAC ativo **não foram validados aqui**.
  Os testes anteriores, iniciados de uma sessão elevada, não detectaram essa
  falha; essa lacuna da validação da 0.9.7 fica registrada.

Solução imediata para quem já baixou a 0.9.7: botão direito no Setup →
**Executar como administrador**. A instalação pode ser reexecutada; não é
necessário apagar banco, configuração ou a pasta de atualizações.

## Publicação

A 0.9.8 usa a mesma chave de assinatura dos instaladores distribuídos. Publicada
na infraestrutura existente (nginx local → túnel SSH → Caddy Oracle), sem alterar
configurações desses serviços. Os hashes das versões 0.9.6 e 0.9.7 foram
comparados antes/depois e permaneceram iguais. Manifesto e assinatura históricos
da nova versão em `latest-0.9.8.json` e `latest-0.9.8.json.sig`.

| Artefato | Bytes | SHA-256 |
| --- | ---: | --- |
| `rhemalice-food-0.9.8.zip` | 33150473 | `9bc8a7596bc20550017e8ed980f827df134db52554de929709dd8ab2489b5472` |
| `RhemAliceFood.Setup-0.9.8.exe` | 4513792 | `6afd0dcdb6e1ffad58977d084fa0969f37ece50b66c1cb9f3aba8dcffd6397ac` |

Evidências locais: `build/installer-098-delphi.log`,
`build/installer-098-release-tests.log`, `build/installer-098-rejected097.log`
e `build/installer-098-package.log`.
