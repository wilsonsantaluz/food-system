# Release candidata 0.9.28 — homologação integrada

**Estado:** candidata local, **não publicada** e **não homologada comercialmente**. Base aprovada:
Fase G (`a460b59`, `0bf055b`, `ee6c5fd`, `c479d43`, `cca0069`).

**Entrega funcional posterior à candidata:** Central de acesso, portal Web na raiz, backup local
com agendamento/histórico, restauração validada, SMTP/fila de e-mails, recuperação de senha e
convite de primeiro acesso (migração 029). Os artefatos de instalação em `build/releases` foram
gerados antes dessas alterações e não devem ser publicados como esta entrega.

## Funcionalidades consolidadas (A–G)

- Autoatendimento por mesa com sessão do garçom, cardápio, carrinho idempotente, acompanhamento de
  produção (incluindo entrega parcial), chamados e conta.
- PDV, salão, KDS, painel público, rastreamento por token e comprovante não fiscal com QR.
- Configuração Desktop de terminais, painel público, setores/limites e produto com preparo.
- PWA/offline com polling, reconexão e atualização controlada; sem fila offline.

## Segurança e estabilidade (Fase H)

- Credencial de display com validade absoluta (90 dias configuráveis), cookie limitado e renovação
  somente por novo pareamento; migração 028 preenche displays existentes.
- Permissões `tracking.issue`/`tracking.revoke` separadas de `orders.read`.
- Token do comprovante cifrado por DPAPI de máquina, leitura autorizada, retenção de 30 dias e
  reimpressão segura; nada em logs.
- HTTP de TV somente com opt-in explícito; HTTPS recomendado para operação e rastreamento.
- Instalador Windows validado em PowerShell 5.1 (instalação, administrador inicial sem
  credencial padrão, serviço, HTTPS, firewall, atualização e desinstalação preservando dados).
  PowerShell 7 pendente.

## Validação

- Playwright 30/30; Vitest 92/92; DUnitX 129/129 e 48/48.
- Tablet: pedidos 6/6, consumo/chamados 3/3, sessão 9/9.
- Painel/rastreio 8/8; impressão 2/2; NFC-e simulada 3/3; contratos 7/7.
- Atualização 023→028 com banco populado 2/2; instalador PowerShell 5.1 1/1.
- Carga local 10/25/50 pollers, 0 erros; números em
  `build/evidence/operational-web/phase-h/performance.json` (não é capacidade máxima).

## Limitações / homologação pendente

- Dispositivos físicos Android/iOS, PWA instalada/quiosque, impressora térmica/QR em papel e TV.
- Reinício real do Windows e acesso por outra máquina no ambiente instalado.
- Instalador no PowerShell 7.
- SEFAZ real, certificado/CSC reais, TEF e Pix.
- Runner Full experimental.

## Instalação e atualização

- Instalação: `RhemAliceFood.Setup-0.9.28.exe` ou `scripts/install-server.ps1`.
- Atualização e recuperação: [docs/homologation/update-recovery.md](homologation/update-recovery.md).
- Operação rápida: [docs/homologation/quick-operation.md](homologation/quick-operation.md).
- Checklists: [docs/homologation/README.md](homologation/README.md).

## Artefatos

Gerados localmente em `build/releases/` (sem upload):

- `rhemalice-food-0.9.28.zip`
- `RhemAliceFood.Setup-0.9.28.exe`
- `latest.json` e `latest.json.sig` (manifesto assinado, com SHA-256 dos arquivos)

## Não fazer

Não publicar sem concluir os bloqueios de homologação física/fiscal. Não considerar esta versão
homologada comercialmente.
