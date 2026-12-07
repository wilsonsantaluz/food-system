# RhemAlice-Food — aplicativo Android (FMX)

Container nativo mínimo para a interface React/PWA do RhemAlice-Food. O app não implementa
regras de negócio, autenticação nem HTTPS: abre a URL completa configurada pelo proprietário e
mantém a credencial de pareamento no WebView.

## Abrir e compilar

1. Abra `RhemAliceFoodTablet.dpr` no Delphi 13 (Florence). O `.dproj` não é mais versionado; a IDE
   gera um novo.
2. Adicione a plataforma **Android64** e confira as opções do projeto (manifesto, ícones, versão).
3. Build gera o APK em `Android64\Debug\RhemAliceFoodTablet.apk` (ou `Release`) quando o SDK
   Android estiver configurado no Delphi. O AAB pode ser gerado pelas opções do projeto/IDE.
4. A assinatura e a publicação são manuais (nenhum certificado é criado por este projeto).

O `AndroidManifest.template.xml` permite HTTP explícito (`usesCleartextTraffic="true"`); HTTPS
continua usando o armazenamento de confiança do Android, sem exceções de certificado.

## Uso

- Primeira execução: informe a URL completa, por exemplo
  `https://192.168.1.143:8443/tablet/menu`.
- A URL fica em `rhemalice-food.ini`, na área privada do aplicativo.
- O botão **Servidor** (barra superior) reabre a configuração; **Voltar** nunca fecha o app.
- A tela é mantida ligada durante o uso.
- JavaScript, DOM Storage e banco do WebView são habilitados pelo FMX; cookies de pareamento
  persistem no armazenamento do WebView enquanto os dados do aplicativo não forem apagados.

## Limitações conhecidas

- **HTTPS:** o certificado da CA interna precisa estar confiável no Android (ver
  `docs/deployment.md`). Sem confiança, o WebView recusa a conexão; não há mecanismo de bypass.
- **Cookies:** se o Android limpar os dados do aplicativo, o tablet volta ao pareamento.
- **Ambiente desta máquina:** o Delphi 13 não tem SDK/NDK/JDK Android configurado (as
  configurações de SDK existentes pertencem ao Delphi 23). A compilação Android não pôde ser
  executada aqui; configure o SDK no Delphi 13 antes de gerar o APK.
