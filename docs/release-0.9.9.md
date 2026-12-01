# Release 0.9.9 — estilo opcional do Setup

A captura do cliente mostra `Style 'Glow' not found`. A 0.9.8 corrigiu o
manifesto UAC usando um recurso de build independente da IDE, mas esse recurso
continha somente o manifesto e não continha o estilo que vinha no recurso da IDE.
`TStyleManager.TrySetStyle('Glow')` tem `ShowErrorDialog=True` por padrão;
portanto, em vez de simplesmente manter o tema nativo, abria uma mensagem modal.

## Correção

- O recurso do Setup inclui `Glow` como `VCLSTYLE` quando o arquivo `Glow.vsf`
  está instalado no Delphi. Não depende de um `.res` antigo da IDE nem de arquivos
  de estilo na máquina do cliente.
- A chamada passa `ShowErrorDialog=False`: sem o estilo opcional, o aplicativo
  continua com o tema nativo do Windows. Não há captura genérica de exceções.
- O manifesto `requireAdministrator` e seu verificador continuam ativos.
- Nenhuma mudança de layout, regras de negócio, servidor, banco ou configurações
  do cliente. As referências em `docs/ui-mockups/` foram consultadas; não há mock
  específico do Setup. ThemeManager, cores semânticas e os recursos DFM foram preservados.

## Testes reais

- `scripts/test-setup-startup.py` abriu a **GUI real** da 0.9.9, sem instalar ou
  atualizar o banco. A janela principal apareceu sem diálogo de erro.
- O mesmo teste com um build separado, compilado **sem qualquer estilo embutido**,
  abriu a GUI real com tema nativo, sem erro.
- O teste rejeitou a 0.9.8 anterior por encontrar o diálogo `Error` antes da tela
  principal. Portanto, o teste reproduz o problema relatado pelo cliente.
- Capturas inspecionadas: `build/setup099-glow.png` (escuro) e
  `build/setup099-native.png` (claro). A diferença esperada é a moldura nativa e a
  paleta clara no fallback; a mensagem inferior pode ocupar duas linhas, sem
  impedir os botões. Não foram redesenhadas telas.
- `scripts/test-delphi.cmd`, build isolado `build/release099`: 120 testes de
  núcleo e 39 de Desktop passaram. `scripts/test-release.py`: 7 testes passaram.
- Verificador do manifesto executado sobre o EXE 0.9.9: `requireAdministrator` confirmado.
- O host continua com UAC desativado; não se afirma ter validado a janela de
  consentimento UAC. A verificação da GUI deste ajuste foi feita em sessão elevada.

Reprodução do teste de abertura, sem instalar:

```powershell
python scripts/test-setup-startup.py <Setup.exe> <pasta-release-local> <captura.png>
```

O teste usa APIs Windows para enumerar janelas e captura com System.Drawing;
não depende de Pillow nem cria dados de demonstração.

## Publicação

A versão foi publicada separadamente da 0.9.8 na infraestrutura existente,
preservando as versões 0.9.6, 0.9.7 e 0.9.8 (hashes comparados antes/depois),
com a mesma chave de assinatura ECDSA. Não houve alteração na configuração do
nginx, do túnel ou do Caddy.

| Artefato | Bytes | SHA-256 |
| --- | ---: | --- |
| `rhemalice-food-0.9.9.zip` | 33346795 | `fef466383832d5ed9e352056d0c5babdb6bb916e243a8e82edf31e475af710e3` |
| `RhemAliceFood.Setup-0.9.9.exe` | 4723712 | `dfb499e915f64a7346d4dcc10fb10bd20ec2d0f050d1802238e2907e710f12bb` |

O EXE baixado da URL oficial teve SHA-256 e manifesto de administrador conferidos,
e sua GUI foi aberta pelo teste real sem erro de estilo. Captura:
`build/setup099-public.png`.
O mesmo Setup executou `--verify-only` contra a origem HTTPS pública, retornando
`version=0.9.9` e `result=ok`: assinatura, SHA-256 dos dois downloads e extração
validados. O manifesto do Setup dentro do ZIP também foi conferido. Evidência:
`build/verify-public099/verify.log`.
