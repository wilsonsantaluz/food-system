# Release 0.9.10 — abertura dos aplicativos após o Setup

Solicitação: ao concluir o Setup, abrir o Desktop e um navegador com o endereço
que o cliente deve usar no tablet para o pareamento.

## Comportamento

Depois que `TSetupEngine.Install` termina com sucesso (serviço operacional e
health validado), a interface executa a conclusão: mostra as URLs reais da rede
no painel de log final, abre `RhemAliceFood.Desktop.exe` da pasta instalada e
solicita ao navegador padrão a abertura de `https://<host>:<porta HTTPS>/tablet`.
Isso vale para instalação, atualização e reparo. Não acontece em falhas,
desinstalação ou `--verify-only`.

A seleção do endereço fica em `Setup.Completion`: usa PublicHost, quando
configurado; caso contrário, usa os IPv4 da rede encontrados pelo diagnóstico
Windows existente e, como alternativa, o nome do computador. Descarta loopback,
endereços link-local e duplicatas. Respeita a porta HTTPS das opções do Setup.
Não exibe mais o placeholder `<IP deste computador>`.

O endereço é o mesmo a abrir no tablet, conectado à rede do restaurante. Um
navegador sem vínculo será levado à tela de pareamento; um navegador já pareado
pode abrir diretamente o cardápio. Não foi implementado pareamento automático
nem alterado o mecanismo de código de uso único. O texto final orienta gerar o
código em Salão e mesas > Terminais e consultar Rede e tablets para os QR Codes
de endereço e certificado. O tablet ainda precisa confiar na CA interna, quando usada.

Os aplicativos são abertos pela sessão interativa do Windows Explorer, segundo
o padrão Microsoft [Execute in Explorer](https://learn.microsoft.com/en-us/windows/win32/shell/samples-execinexplorer),
em vez de criar filhos que herdem o token elevado do Setup. As chamadas COM
conferem HRESULT. Falha de abertura é mostrada como aviso no painel final, com
o caminho ou endereço para abertura manual; não invalida uma instalação já saudável.

O Desktop conserva sua configuração de estação. Caso o cliente tenha alterado
a porta HTTP do servidor, poderá informar a porta em Configurar esta estação.
Não foram modificados credenciais, banco, migrações nem configurações de estação.

## Validação

- Build isolado `build/release0910final`: `scripts/test-delphi.cmd`, 123 testes
  de núcleo e 39 de Desktop passaram, sem falhas.
- Três novos testes cobrem PublicHost/porta personalizada, exclusão de endereços
  locais/duplicados e fallback para nome do computador.
- `scripts/test-release.py`: 7 testes de assinatura, download, extração,
  adulteração e recusa de sobrescrita passaram. O modo de diagnóstico não abriu aplicativos.
- GUI real do novo Setup abriu sem erro de estilo; manifesto embutido continua
  `requireAdministrator`.
- Um probe Delphi chamou o mesmo lançador de conclusão com o Desktop instalado
  em caminho com espaços/parênteses e a URL LAN `https://192.168.1.143:8443/tablet`.
  O processo Desktop teve o Explorer como pai; a janela administrativa ficou
  visível, e o navegador padrão Edge abriu a PWA via HTTPS. Nesse perfil já havia
  um vínculo de terminal, e a PWA redirecionou ao cardápio, sem novo pareamento.
- Capturas inspecionadas: `build/completion-0910-desktop.png`,
  `build/completion-0910-browser.png` e `build/setup0910-startup.png`.
- Referências visuais consultadas: biblioteca de mocks e tokens. Nenhuma estrutura
  de tela ou evento DFM mudou: a conclusão usa os rótulos e o memo já existentes.
- Limites: não foi reinstalado o ambiente do usuário para testar a conclusão,
  não houve teste em tablet físico e o host tem UAC desativado. A execução como
  usuário comum em um host com UAC ativo não foi confirmada nesta máquina.

Evidências: `build/installer-0910-final-delphi.log`,
`build/installer-0910-release-tests.log`, `build/installer-0910-launch.log`.

## Publicação

Artefatos e validação da URL pública serão registrados após a publicação.
