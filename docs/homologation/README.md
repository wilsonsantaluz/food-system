# Homologação — Fase H (2026-12-04)

Escopo funcional congelado. Este diretório reúne os checklists e o estado real da release
candidata. Aprovação em teste automatizado **não** equivale a homologação física, fiscal ou
comercial.

## Estado por área

| Área | Estado | Evidência/observação |
| --- | --- | --- |
| Instalação limpa, administrador inicial, serviço, HTTP/HTTPS, firewall, URL ACL, atualização e desinstalação | **Validado em ambiente instalado** (Windows PowerShell 5.1) | `build/evidence/operational-web/phase-h/installer-powershell51.log`: admin criado pelo AdminTool sem senha padrão, login 201 e admin/admin 401; serviço, delayed-auto, certificados/firewall, banco/config/imagens e desinstalação preservados |
| Instalador no PowerShell 7 | **Bloqueado** | `pwsh` ausente na máquina; instalar PowerShell 7 ou definir `PWSH_EXE` e repetir |
| Reinício real do Windows e acesso por outra máquina | **Aguardando validação assistida** | O teste confere `Start=2`/`DelayedAutoStart=1` e health local; reboot e cliente de rede exigem a máquina alvo |
| Atualização 023→028 com banco populado | **Validado automaticamente** | `test-migration-upgrade.py`: backup copiado antes, empresa/produto/comanda/pagamento/usuário/perfil/terminal preservados, migrações reaplicadas e segundo reinício seguro |
| Segurança do painel e rastreio | **Validada automaticamente** | Expiração absoluta (90 dias configuráveis), cookie limitado, renovação por pareamento, revogação; `tracking.issue`/`tracking.revoke`; token do comprovante cifrado por DPAPI e retenção de 30 dias |
| Cenário restaurante/balcão/exceções | **Validado automaticamente em suítes integradas** | Mapa em [operational-scenarios.md](operational-scenarios.md) |
| NFC-e/ACBr com SEFAZ simulada | **Validado automaticamente** | Autorização 100, rejeição/retransmissão, contingência, duplicidade, denegada, cancelamento, consulta e inutilização |
| SEFAZ real, certificado A1 real, CSC, TEF, PIX dinâmico | **Aguardando homologação externa** | Sem credenciais/autorização; ver [fiscal-payments.md](fiscal-payments.md) |
| Chrome Android, PWA instalada, quiosque, iOS/iPadOS, impressora térmica, TV | **Aguardando validação assistida** | Roteiro em [physical-devices.md](physical-devices.md) |
| Desempenho local | **Medido, não é capacidade máxima** | `build/evidence/operational-web/phase-h/performance.json`: 10/25/50 pollers simultâneos, 0 erros, latência p95 de 380 ms/1,44 s/2,41 s no hardware registrado |
| Runner `validate.py` | **Melhorado e parcialmente validado** | Timeouts explícitos por etapa, encerramento da árvore de processos, logs e relatório; Full continua experimental |
| Evidências comerciais | **Preparadas** | `build/evidence/commercial/phase-h/`, indexado em [commercial-evidence.md](commercial-evidence.md) |

## Classificação das funcionalidades

- **Implementada e validada automaticamente:** catálogo, cardápios/preços, organização,
  usuários/perfis, salão/comandas, pedidos, produção/KDS, caixa, pagamentos internos, divisão,
  impressão ESC/POS, PWA/tablet, painel público, rastreamento, comprovante não fiscal, configuração
  Desktop de painel/produção e migrações 023–028.
- **Validada em ambiente instalado:** serviço Windows, URL ACL/HTTP.sys, HTTPS/CA, firewall,
  publicação web, atualização com banco/configuração preservados e desinstalação (PowerShell 5.1).
- **Validada em equipamento físico:** nenhuma nesta sessão.
- **Aguardando homologação externa:** SEFAZ real, certificado/CSC, TEF, PIX, aparelhos
  Android/iOS, impressora térmica/QR em papel e TV.
- **Bloqueada:** instalador PowerShell 7 (falta `pwsh`); reinício real do Windows e cliente de outra
  máquina (sem máquina alvo nesta sessão).
- **Fora do escopo da fase:** SaaS, rastreamento remoto, novos módulos administrativos, reescrita
  arquitetural, novos provedores TEF/PIX e impressão automática no fechamento.

## Documentos

- [Instalação](installation.md)
- [Cenários operacionais e cobertura](operational-scenarios.md)
- [Checklist de equipamentos físicos](physical-devices.md)
- [Fiscal e pagamentos](fiscal-payments.md)
- [Atualização e recuperação](update-recovery.md)
- [Operação rápida](quick-operation.md)
- [Desempenho local](performance.md)
- [Evidências comerciais](commercial-evidence.md)
- [Checklist da release](release-checklist.md)
- [Release 0.9.28](../release-0.9.28.md)

## Bloqueios de publicação

1. Homologação em aparelho físico e quiosque.
2. Impressora térmica/QR em papel.
3. SEFAZ real e meios de pagamento integrados (TEF/PIX).
4. Reinício real do Windows e acesso por outra máquina no ambiente instalado.
5. Repetição do instalador no PowerShell 7.
6. Homologação do runner Full.
