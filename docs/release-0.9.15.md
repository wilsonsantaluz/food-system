# Release 0.9.15 — tela final nativa do instalador (Fase 9.8.1)

## Comportamento

- Após a instalação bem-sucedida, a janela do Setup troca o console de execução por uma **tela final
  nativa**, no layout de `docs/ui-mockups/setup-final-native.svg`:
  identidade RhemAlice-Food, confirmação, QR Code real e grande, URL HTTP de configuração abaixo do QR,
  instruções resumidas para Android e iPhone/iPad, checkbox **Abrir RhemAlice-Food ao concluir** e
  botão **Concluir**.
- O navegador **não** é aberto automaticamente na página `/setup`.
- Logs e diagnósticos ficam em **Detalhes da instalação**, inicialmente recolhidos; o botão volta para a
  tela de conclusão.
- O QR é gerado localmente por `RhemAliceFood.Setup.QrCode` (ACBr DelphiZXingQRCode), a partir de
  `TSetupOptions.ServerIp` e `TSetupOptions.Port`, sem BOM, Unicode, emojis ou internet.
- A página web `/setup` não foi alterada nesta versão.

## Evidência da janela final

Captura: `build/evidence/setup-final-native.png` (janela nativa do Setup, 1168×1017).
Ela mostra o QR, a URL `http://192.168.1.143:8090/setup`, os cartões Android/iPhone, o checkbox e o
botão Concluir.

O QR foi recortado da captura e **decodificado localmente**, resultado exato:

```
http://192.168.1.143:8090/setup
```

A captura foi obtida com a opção de diagnóstico `--preview-finish` do próprio Setup, que abre a mesma
tela final com a configuração atual sem reconfigurar o serviço em produção desta máquina. A execução
completa do instalador em ambiente de homologação continua sendo do proprietário.

## Validação executada

- Build oficial do servidor, Setup e Desktop: OK.
- Setup 0.9.15 abre; tela final nativa renderizada e capturada.
- QR da captura decodificado com a URL exata acima.
- Publicado: `latest.json` = 0.9.15; Setup com 4.871.168 bytes; zip com 33.440.445 bytes; assinatura
  presente e hashes conferidos.

## Publicação

- https://santaluz.ddns.net/rhemalice-food/latest.json
- https://santaluz.ddns.net/rhemalice-food/RhemAliceFood.Setup-0.9.15.exe
- https://santaluz.ddns.net/rhemalice-food/rhemalice-food-0.9.15.zip
- Alias `RhemAliceFood.Setup.exe` atualizado.

## Limites

- A instalação real completa e a leitura do QR por câmera física serão confirmadas pelo proprietário.
- O Windows está com a rede `SANTALUZ 2` no perfil Público; os tablets não alcançam o servidor até
  mudar para Privada.
