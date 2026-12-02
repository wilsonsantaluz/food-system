# Release 0.9.14 — QR Code real e página de configuração revisada (Fase 9.8.1)

## Comportamento

- **Tela final do Setup** simplificada: identidade RhemAlice-Food, mensagem de conclusão, QR Code real e
  grande da página HTTP de configuração, orientação de Wi-Fi, passos curtos para Android e iPhone/iPad e
  botão **Concluir**. Endereços, serviço, banco, migrations, certificado, validade, SHA-256 da CA,
  identificador e logs ficam em **Informações técnicas**, recolhidas e fechadas por padrão.
- O QR é gerado pela unidade compartilhada `RhemAliceFood.Setup.QrCode` (ACBr DelphiZXingQRCode), sem
  BOM/ECI, caracteres Unicode, emojis, imagens ilustrativas ou placeholders. O conteúdo é a URL HTTP de
  configuração calculada a partir do IP e da porta da instalação.
- **Página de configuração dos dispositivos** em três etapas (certificado, conexão segura, aplicativo),
  mobile-first, com detecção e troca manual de Android/iPhone/iPad/Windows. O símbolo de naipe foi
  substituído por um SVG de escudo com marca de confirmação. Android tem instruções recolhíveis por
  fabricante; iOS usa perfil `.mobileconfig` com confiança total explícita.
- Downloads revisados: `.crt` em DER com `application/x-x509-ca-cert` e `attachment;
  filename="rhemalice-food-ca.crt"`; perfil iOS com `application/x-apple-aspen-config`.

## Verificação do QR Code

O QR foi gerado com o mesmo código do Setup e **decodificado localmente** (bitmap BMP real, sem serviços
externos). Conteúdo decodificado:

```
http://192.168.1.143:8090/setup
```

Sem BOM, sem caracteres invisíveis: exatamente a URL de configuração da instalação. O IP e a porta vêm
dinamicamente de `TSetupOptions.ServerIp` e `TSetupOptions.Port`.

## Validação executada

- Build oficial do servidor, Setup e Desktop: OK.
- Setup 0.9.14 abre com o novo formulário sem erro.
- Página `/setup` em servidor temporário: SVG de escudo presente, símbolo de naipe ausente; etapas e
  downloads com MIME/disposition corretos.
- Publicado: `latest.json` = 0.9.14; Setup com 4.866.048 bytes; zip com 33.438.384 bytes; assinatura
  presente e hashes conferidos.

## Publicação

- https://santaluz.ddns.net/rhemalice-food/latest.json
- https://santaluz.ddns.net/rhemalice-food/RhemAliceFood.Setup-0.9.14.exe
- https://santaluz.ddns.net/rhemalice-food/rhemalice-food-0.9.14.zip
- Alias `RhemAliceFood.Setup.exe` atualizado.

## Limites

- A leitura do QR pela câmera física será confirmada na homologação do proprietário.
- O Windows está com a rede `SANTALUZ 2` no perfil Público; os tablets não alcançam o servidor até
  mudar para Privada.
