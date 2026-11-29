# Etapa 3.1 — Qualificação criptográfica

Data: 2026-11-28. Incremento de infraestrutura; sem endpoint de autenticação
ou alteração de UI neste commit.

## Entrega

libsodium 1.0.22 compilada em Win32 do commit oficial fixado, licenças documentadas,
binding Delphi de Argon2id e RNG, interfaces Application, build reproduzível a partir
do lock e ferramenta de medição. Decisão detalhada no ADR-0005.

`scripts/test-delphi.cmd` compilou seis projetos e passou nos 34 testes core e
16 desktop (50 no total), incluindo seis novos testes criptográficos. Foram
verificados vetor independente, salts únicos, rejeição de senha/PHC inválidos,
Unicode, tokens e bloqueio de biblioteca ausente. `RhemAliceFood.CryptoProbe.exe`
executou cinco hashes/verificações e gravou tempos sem segredos. Não houve
alteração do React/API/UI neste incremento; a rodada completa de regressão e
capturas imediatamente anterior está registrada em `phase-3.0-report.md`.

Arquivos: `dependencies/*`, `scripts/prepare-sodium.ps1`, `scripts/build-delphi.cmd`,
`RhemAliceFood.Application.Security.pas`, `RhemAliceFood.Infrastructure.Sodium.pas`,
`RhemAliceFood.Crypto.Tests.pas`, `RhemAliceFood.CryptoProbe.dpr`, registro no runner,
ADR-0005, README, atualização de segurança e este relatório.

Limites: executar esse binding não implementa bootstrap, autorização ou sessões.
O manifesto de hash é local e não substitui proteção da instalação. Os tempos
são deste ambiente, não uma garantia de desempenho em todos os terminais.
Próximo incremento: bootstrap local e autenticação/sessões usando os parâmetros
já aprovados, mantendo endpoints comerciais fechados até checagem de autorização.
