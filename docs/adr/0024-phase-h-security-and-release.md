# ADR-0024: Segurança de credenciais, rastreio e comprovante na Fase H

- **Status:** aceito e implementado na Fase H (2026-12-04)
- **Relaciona-se:** ADR-0022, ADR-0023, `homologation/`

## Contexto

A Fase G encerrou o escopo funcional. Antes de uma release candidata era preciso fechar três
lacunas de segurança: credencial do painel sem vencimento absoluto, rastreio usando `orders.read`
e token de rastreio em texto puro no trabalho de impressão. Também era necessário impedir HTTP
silencioso para a TV.

## Decisão

1. **Validade absoluta da credencial do display:** `table_terminal_credentials.expires_at` passa a
   ser gravada no pareamento de um terminal `display`, com os dias de
   `public_panel_settings.credential_days` (90 quando não configurado). A consulta ignora
   credencial vencida; o `Max-Age` do cookie é limitado ao tempo restante, então renovar o cookie
   não estende a validade. Novo pareamento é a renovação administrativa e revoga a credencial
   anterior. Credenciais de display existentes recebem 90 dias na migração; tablets continuam sem
   vencimento absoluto.
2. **Permissões próprias do rastreio:** `tracking.issue` e `tracking.revoke` são criadas e
   concedidas apenas ao perfil de instalação. Não são herdadas automaticamente de `orders.read`;
   perfis operacionais precisam recebê-las explicitamente. As rotas de token e o comprovante usam
   essas permissões (`print_jobs.write` continua exigida no comprovante).
3. **Token do comprovante em repouso:** o conteúdo do trabalho guarda
   `/rastreio#t={{TRACKING_TOKEN}}`; o token real é cifrado com DPAPI de máquina
   (`CryptProtectData`) e somente materializado na leitura autorizada de `print_jobs.read`. Não há
   chave fixa no código. Reimpressão volta ao marcador e cifra novamente. A retenção remove
   trabalhos `tracking` impressos/falhos após 30 dias, preservando os referenciados por
   reimpressão. Logs continuam sem tokens.
4. **HTTP da TV:** `RequirePanelTransport` exige HTTPS, loopback ou
   `RHEMALICE_FOOD_PANEL_ALLOW_HTTP=true`. O opt-in é explícito e documentado; não há downgrade
   silencioso. Rastreamento continua exigindo HTTPS/loopback/opt-in de tablet.
5. **Migração 028:** coluna de validade, coluna cifrada do comprovante, backfill de displays,
   índices e permissões. Migrações publicadas permanecem imutáveis.

## Consequências

- Backup restaurado em outra máquina não decifra comprovantes antigos; emita novos. A credencial
  hash do terminal continua válida até a validade absoluta do display.
- Operadores existentes precisam receber `tracking.issue`/`tracking.revoke`; a instalação não
  amplia privilégios de perfis existentes.
- O instalador foi validado em PowerShell 5.1; PowerShell 7, equipamentos físicos e SEFAZ real
  seguem como homologação assistida.
- Nenhum XML fiscal, NFC-e, TEF ou PIX foi alterado nesta fase.
