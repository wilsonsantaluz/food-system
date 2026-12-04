# Desempenho local — Fase H

Fonte: `build/evidence/operational-web/phase-h/performance.json` (2026-12-04).

## Condições

- Windows 11, Intel i7-1165G7, 8 processadores lógicos, 24 GB RAM.
- Servidor Horse/HTTP.sys + Firebird Embedded no mesmo computador, porta loopback, HTTPS desligado.
- Banco descartável com 30 produtos, um tablet e um display; sem imagens pesadas.
- 10, 25 e 50 **pollers concorrentes** (não aparelhos físicos), alternando cardápio (5,8 KB) e
  painel público, 3 requisições por poller após aquecimento.

## Resultado

| Pollers | Requisições | Erros | Cardápio p50/p95 | Painel p50/p95 | CPU da janela | Δ memória privada |
| --- | --- | --- | --- | --- | --- | --- |
| 10 | 30 | 0 | 228 / 380 ms | 392 / 534 ms | 2,0 s | +5,8 MB |
| 25 | 75 | 0 | 578 / 1.185 ms | 968 / 1.443 ms | 5,0 s | +8,6 MB |
| 50 | 150 | 0 | 1.012 / 1.641 ms | 1.418 / 2.414 ms | 7,8 s | +17,8 MB |

Handles/threads cresceram com a concorrência e permaneceram limitados; não houve erro. Uma
execução exploratória inicial chegou a 100 requisições simultâneas e apresentou 500/timeouts no
mesmo processo; o limite não foi promovido a capacidade suportada.

## Não medido / não declarado

- Não é capacidade máxima; não representa 50 aparelhos físicos, Wi-Fi real ou imagens grandes.
- Não foram medidos planos de consulta Firebird, crescimento histórico/fila em dias, latência de
  fechamento com muitos itens ou concorrência de pagamentos sob carga (cobertos funcionalmente por
  outras suítes, não por esta medição).
- O polling real do tablet é 15 s e o do painel 4 s; a carga usou requisições contínuas para
  estressar o servidor.
- Otimizações só devem ser feitas se um gargalo for reproduzido com hardware/volume reais.
