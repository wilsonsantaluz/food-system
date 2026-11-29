# Etapa 3 — Relatório de implementação (3.1 a 3.5)

Data: 2026-11-29. Continua `phase-3.1-auth-report.md`. Todos os dados de teste são
sintéticos. Decisões: ADR-0007 (telas em .dfm), ADR-0008 (cadastros/RBAC), ADR-0009 (shell).

## Entregue

**3.1 Organização e segurança**
- CRUD protegido de grupos, empresas e estabelecimentos (já existente; agora com telas).
- Usuários (criar, alterar, inativar, redefinir senha — ambos revogam sessões), perfis
  com permissões atômicas, vínculos de instalação/empresa/estabelecimento, contextos do
  usuário (`/v1/me/contexts`). Perfil inicial protegido; último vínculo administrativo
  não removível; não é possível inativar a si mesmo.
- Correções de segurança encontradas pelo uso paralelo da interface:
  *shared cache* do SQLite (padrão do FireDAC) devolvia `SQLITE_LOCKED` sob concorrência;
  e o relógio da sessão era lido antes do bloqueio de escrita, o que **revogava sessões
  válidas** quando duas requisições chegavam juntas. Ambos corrigidos com teste de regressão.

**3.2 Catálogo** — categorias, unidades, produtos (código único sem diferenciar
maiúsculas, categoria e unidade obrigatórias), imagens PNG/JPEG validadas pelo conteúdo,
disponibilidade por estabelecimento, resumo do catálogo.

**3.3 Cardápios e preços** — cardápios por filial e canal (salão/delivery), itens,
preços em centavos inteiros com vigência `[início, fim)` sem sobreposição (gatilho no
banco), cardápio resolvido no momento (`menu-view`), sem preço padrão.

**3.4 Ambientes e mesas** — ambientes e mesas por filial, identificação única por
ambiente, capacidade opcional, sem estados de ocupação persistidos.

**3.5 Integração**
- VCL: tela de acesso, shell ERP, dashboard, telas de cadastro de todos os módulos
  (todas em .dfm, componentes padrão), contexto empresa/filial no cabeçalho, menu e
  atalhos conforme RBAC, temas Glow/claro/escuro em tempo de execução.
- React (tablet/celular): login, cardápio por canal com preços e imagens, mapa de mesas;
  laboratório visual em `#laboratorio`. Proxy same-origin do Vite só repassa GET, login
  e logout. Token apenas em memória.
- OpenAPI atualizado (42 rotas), migrações 005/006 aditivas (001–004 inalteradas).
- Dados de exemplo como migração versionada separada (`sample_migrations`), aplicada
  apenas por `RhemAliceFood.AdminTool sample`; não cria usuários.

## Testes executados (todos passando nesta máquina)

| Suíte | Resultado |
|---|---|
| `scripts\test-delphi.cmd` — DUnitX core | 59/59 |
| `scripts\test-delphi.cmd` — DUnitX desktop | 26/26 |
| `test-security-api.py` (Indy + SQLite reais) | 8/8 |
| `test-organization-api.py` (antes não executava: import quebrado) | 8/8 |
| `test-catalog-api.py` (RBAC, isolamento, IDs adulterados, preços, mesas, imagens, concorrência) | 12/12 |
| `test-sample-data.py` | 1/1 |
| `test-contracts.py` | 6/6 |
| Vitest | 13/13 |
| `npm run build` (tsc estrito + Vite) | ok |
| `test-web-e2e.py` → Playwright (API real; 1440/768/390 px) | 8/8 |
| `test-desktop.ps1 -Security` (VCL real: login, contexto, cadastro pela tela, temas, offline, token não persistido) | ok |

## Evidências

Capturas reais em `build/evidence` (não versionado): `vcl-login.png`,
`vcl-login-dark.png`, `vcl-login-offline-dark.png`, `vcl-dashboard-1366-glow.png`,
`vcl-dashboard-1366-light.png`, `vcl-dashboard-1366-dark.png`,
`vcl-dashboard-demo-*` (1366, 1920×1080, 2560×1440; Glow e claro),
`vcl-menu-collapsed-glow.png`, `vcl-catalog-*`, `vcl-menu-preview-glow.png`,
`vcl-floor-map-glow.png`, `vcl-users-glow.png`, `vcl-organization-glow.png`,
`react-ops-menu-*.png`, `react-ops-tables-*-dark.png`.

## Limitações

- Vendas, pedidos, atendimento, caixa e notificações não existem: o dashboard mostra
  "indisponível" (ou dados fictícios identificados no Modo demonstração).
- Escala do monitor de teste: 125%. 1280×720 a 100% não foi verificado; a 125% a janela
  mínima (1180×680 lógicos) excede 1280×720 físicos. Ver ADR-0009.
- Itens do menu lateral não recebem foco por Tab (Ctrl+1..6 / Ctrl+B disponíveis).
- Listagens VCL mostram até 100 registros por consulta (com aviso e pesquisa).
- Navegador: integração apenas same-origin em ambiente controlado (proxy Vite). Produção
  web exige HTTPS, cookie HttpOnly/Secure/SameSite e CSRF — **decisão pendente**.
- Retenção de auditoria e política de backup conjunto banco+imagens: pendentes.
- `npm audit`: não tratado nesta etapa (tarefa separada).

## Próximos passos sugeridos

1. Validar com o responsável: regra padrão de disponibilidade (sem registro = disponível),
   perfis sugeridos (gerente, caixa, garçom, cozinha) e retenção de auditoria.
2. Etapa de atendimento (comandas/pedidos) para alimentar ocupação e indicadores reais.
3. Decidir o modelo de sessão web para produção (cookie + CSRF + HTTPS).
