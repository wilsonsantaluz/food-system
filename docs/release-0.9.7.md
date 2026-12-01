# Release 0.9.7 — registro do serviço Windows

**Falha identificada posteriormente no Setup publicado:** o EXE contém manifesto
`asInvoker`, selecionado de um recurso antigo da IDE. Em máquinas com UAC ativo,
a instalação precisa ser iniciada com **Executar como administrador**. A correção
está documentada na [release 0.9.8](release-0.9.8.md). Os testes abaixo partiram
de sessão elevada e não validaram o pedido de elevação do EXE.

## Causa raiz

O Windows PowerShell 5.1 reconstrói a linha de comando de executáveis nativos.
As aspas internas de `binPath` na chamada antiga a `sc.exe create` não eram
preservadas como esperado. O caminho com espaços/parênteses e os argumentos
`--service RhemAliceFoodServer` chegavam ao parser do SC de forma incompatível.
Uma reprodução controlada com nome descartável confirmou o retorno **1639**.
O `DisplayName` também dependia da conversão de argumentos nativos.

A criação usa agora `New-Service -BinaryPathName -DisplayName`. A atualização
usa `Win32_Service.Change` via CIM, conferindo seu `ReturnValue`. O texto gravado é
`"<caminho absoluto>\RhemAliceFood.Server.exe" --service <nome>`; os argumentos
esperados pelo Delphi não mudaram. `sc.exe` recebe apenas argumentos simples para
início atrasado e recuperação. Todos os retornos são conferidos. O instalador lê
`ImagePath`, `Start=2` e `DelayedAutoStart=1` do Registro antes de continuar.

Referências: [New-Service (5.1)](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/new-service?view=powershell-5.1)
e [New-Service (7)](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/new-service?view=powershell-7).

## Reexecução e atualização

- Serviço existente é parado antes da cópia; o instalador aguarda a saída do
  processo para liberar executável e DLLs. Não remove/recria o serviço na atualização.
- Certificados internos válidos e regras de firewall existentes são reutilizados;
  a identidade das regras é preservada. Associações SSL compatíveis e URL ACLs
  existentes são mantidas. Associações SSL de outro aplicativo são recusadas.
- Consultas `netsh` conferem códigos de saída. Ausência de SSL pode retornar 1 ou 2;
  URL ACL ausente pode retornar zero. Uma enumeração bem-sucedida confirma ausência
  antes da criação, sem tratar falhas de consulta como sucesso.
- Portas, nomes e certificado explicitamente configurados são preservados na
  reexecução quando seus parâmetros são omitidos; chaves e seções não gerenciadas
  do INI permanecem. Arquivos `.ini`, `.fdb` e `.fbk` não são copiados do pacote
  sobre os arquivos do cliente. Migrações publicadas permanecem inalteradas.
- O sucesso exige serviço `Running`, HTTP **e** HTTPS com status 200 e JSON
  `status=ok`. `-NoStart` informa apenas configuração, sem afirmar operação.
- Publicação recusa artefatos locais existentes e verifica colisões no destino
  antes de enviar uma versão. A release 0.9.6 não deve ser sobrescrita.

## Validação

Ambiente: Windows NT 10.0.26300, processo elevado, Windows PowerShell
5.1.26100.10068 e PowerShell 7.7.0 portátil oficial. Recursos de teste usam nomes
únicos, portas livres e diretórios descartáveis. **Não foi usada VM**: o isolamento
é de serviço, portas, certificados, firewall e dados na máquina Windows local.

Comandos de reprodução:

```powershell
$env:RHEMALICE_FOOD_BUILD_DIR = '<build Delphi completo>'
$env:PWSH_EXE = '<PowerShell 7>\pwsh.exe'
python scripts/test-installer.py
python scripts/test-release.py
```

`test-installer.py` executa em cada PowerShell: instalação limpa com caminho
contendo espaços e parênteses; registro e início reais no SCM; leitura do
ImagePath e início atrasado; health por HTTP e HTTPS com certificado verificado;
reparo do estado parcial (binários/configuração/TLS/firewall existentes sem serviço);
atualização com serviço em execução; comparação de certificados, identidades de
firewall e registros HTTP.sys; preservação de uma linha sentinela em banco Firebird,
seção personalizada no INI e arquivo de cliente. Um overlay PE descartável força
a troca real do executável na atualização, conferida por SHA-256. A limpeza de
recursos de teste também verifica que banco e configuração permanecem.

Resultados em 01/12/2026:

| Verificação real | Resultado |
| --- | --- |
| Instalação, reparo parcial e atualização no PowerShell 5.1 | Passou |
| Instalação, reparo parcial e atualização no PowerShell 7.7 | Passou |
| Repetição com troca efetiva do EXE, SHA-256 e comparação HTTP.sys (5.1 e 7.7) | Passou nos dois |
| ImagePath, DisplayName, início atrasado e health HTTP/HTTPS | Passou |
| Linha sentinela Firebird, configuração personalizada e arquivo do cliente | Preservados |
| Certificados, IDs de firewall e associações HTTP.sys na reexecução | Preservados |
| `scripts\test-delphi.cmd` em `build\release097` | 120 testes de núcleo + 39 de Desktop passaram |
| `npm test` / `npm run build` em `src\web` | 74 testes e build passaram |
| `python scripts/test-release.py` | 7 testes passaram: assinatura, adulteração, download, extração e recusa de sobrescrita |
| Setup real `--verify-only` sobre a release local 0.9.7 | `result=ok` |
| Setup oficial atualizado baixado do Caddy, verificando a origem HTTPS pública | `version=0.9.7`, hashes conferidos, extração e `result=ok` |
| Setup oficial 0.9.6 verificando a 0.9.7 pela origem HTTPS pública | `version=0.9.7`, hashes conferidos, extração e `result=ok` |

O primeiro build tentou usar `build\delphi`, cujo servidor estava em execução;
o compilador recusou sobrescrever o EXE. Nenhum processo existente foi encerrado:
o build completo e os testes passaram usando `build\release097`. Os avisos de
compilação das dependências continuam existentes. Os testes de instalação iniciais
detectaram os casos de retorno do `netsh` acima e uma mudança indevida de SAN na
reexecução (IPs de AllowedHosts eram adicionados como DNS); ambos foram corrigidos
antes das execuções finais bem-sucedidas.

Evidências locais (geradas, fora do Git):
`build/installer-097-final-ps51.log`, `build/installer-097-final-ps7.log`,
`build/installer-097-delphi.log`, `build/installer-097-web-test.log`,
`build/installer-097-web-build.log`, `build/installer-097-release-tests.log` e
`build/verify-release097-local2/verify.log`,
`build/verify-public097-current/verify.log` e
`build/verify-public097-previous/verify.log`. Os scripts extraídos pelos dois Setups
oficiais foram comparados byte a byte com os scripts usados nos testes reais.

## Artefatos e publicação

Pacote gerado em `build/releases/0.9.7`, com a chave ECDSA P-256 já usada pelo
Setup distribuído, sem rotação. O manifesto assinado inclui tamanhos e SHA-256:

| Artefato | Bytes | SHA-256 |
| --- | ---: | --- |
| `rhemalice-food-0.9.7.zip` | 33514489 | `703f967f86f4bc408c590c0cbd3990cdd919cb79f7f4953153bfce37417c700a` |
| `RhemAliceFood.Setup-0.9.7.exe` | 4905472 | `76761314ea0a15820c3027f239a329b7673e2d8b319da91577c67591ea790141` |

Publicado por SSH/SFTP no diretório existente `/srv/rhemalice-food/releases`
da máquina local `192.168.1.61` (nginx, encaminhado por túnel SSH ao Caddy na Oracle).
Não houve alteração do Caddy nem da infraestrutura
Oracle. Os arquivos versionados foram enviados e seus hashes conferidos antes da
troca de `RhemAliceFood.Setup.exe`, `latest.json.sig` e `latest.json` por renomeação.
Manifestos assinados históricos: `latest-0.9.6.json[.sig]` e
`latest-0.9.7.json[.sig]`. Credenciais não foram gravadas no projeto.

A release 0.9.6 permaneceu com os mesmos hashes antes e depois da publicação:

- ZIP: `db69735229bd1d8f96aad51284a6ee666f42c44f00e89c64d8856494561235a3`.
- Setup: `902a831c39c34194f138d008e1b763a3afbec748ca2f7a6abd260252184b3d50`.

Download oficial: [RhemAliceFood.Setup.exe](https://santaluz.ddns.net/rhemalice-food/RhemAliceFood.Setup.exe).
O fluxo visual completo do assistente não foi automatizado; a instalação real
foi exercitada pelos scripts chamados pelo Setup, com recursos Windows reais.
