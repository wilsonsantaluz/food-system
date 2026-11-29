# Refatoração arquitetural — progresso

Especificação: "RhemAliceFood — Architectural Refactoring Specification" (fases 0–6).
Uma fase por sessão. Nenhum commit ou push é feito automaticamente.

## Fase 0 — Auditoria e diagnóstico (2026-11-29) — concluída

### Trabalho concluído

- Leitura integral do servidor (Domain, Application, Infrastructure, API, `.dpr`),
  do projeto de testes, dos scripts de build/teste e dos documentos/ADRs relevantes.
- Verificação da regra de dependência por busca nos `uses`.
- Linha de base real de compilação e testes.
- Relatório: [`assessment.md`](assessment.md) (26 achados com arquivo, símbolo,
  linha, evidência, impacto e proposta; pontos fortes a preservar; decisões D1–D11).

### Arquivos alterados

- `docs/architecture/assessment.md` (novo)
- `docs/architecture/progress.md` (novo)

Nenhum código de produção, arquivo de projeto, migração ou banco foi alterado.

### Decisões tomadas

Nenhuma decisão arquitetural foi tomada; as decisões pendentes estão em
`assessment.md` § 8. Recomendações: piloto **Organization**, motor declarativo
**híbrido**, composição **explícita** sem container, medir antes de alterar
transações de autenticação.

### Testes executados e resultados reais

- `scripts\test-delphi.cmd`: **falhou antes de compilar**:
  `F2039 Could not create output file ...\build\delphi\RhemAliceFood.Server.exe`.
  `RhemAliceFood.Server.exe` (PID 13156) e `RhemAliceFood.Desktop.exe` (PID 21476)
  estavam em execução a partir de `build\delphi`. Os processos não foram encerrados.
- Mesma sequência `dcc32` com saída isolada em diretório temporário:
  - Server, AdminTool, Tests, Desktop.TestRunner: compilam, 0 erros, 0 avisos (só hints H2443/H2219).
  - DUnitX core: 59/59 aprovados. DUnitX desktop: 38/38 aprovados.
- Python: `test-contracts` 6/6, `test-security-api` 8/8, `test-organization-api` 8/8,
  `test-catalog-api` 12/12, `test-sample-data` 1/1. Executado contra os binários
  de `build\delphi` e contra binários recém-compilados do `HEAD`, com resultados iguais.
- Web (Vitest/`npm run build`): não executado; sem alterações web.

### Problemas pendentes

- Decisões D1–D11 (`assessment.md` § 8) aguardam o responsável.
- `scripts\build-delphi.cmd` usa um diretório de saída fixo e falha com o app aberto (T-03).
- Pedidos/pagamentos/fiscal/estoque não têm regras aprovadas (D9); NFEServer sem contrato (D10).

### Próxima tarefa

**Fase 1 — arquitetura alvo e decisões**, após resposta às decisões D1–D6:

1. ADRs: motor declarativo × agregados (substitui parcialmente o ADR-0008),
   contexto transacional por requisição (revisa ADR-0002/0006), Composition Root.
2. Desenho de `Domain.Shared` (`TEntityId`, `TMoney`, `TInstant`, exceções), da
   política de acesso em Application e do contexto de persistência por requisição.
3. Script de verificação de dependências entre camadas (T-02) e teste que congela
   os checksums das migrações publicadas (I-05). Ambos sem alterar comportamento.
4. Plano detalhado do piloto Organization (Fase 3).
