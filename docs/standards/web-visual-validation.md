# Validação web por impacto (Web-Visual)

Norma permanente para o front-end React. O objetivo é validar a alteração real, não o sistema
inteiro, e nunca transformar ajuste de cor, espaçamento, sombra ou animação em regressão completa.

## Causa da lentidão identificada (auditoria de 2026-12-05)

O custo não estava na compilação Delphi (incremental, poucos segundos) nem na preparação do banco
(`database_prepare ≈ 2,7 s`). A evidência disponível:

| Fonte | Custo observado | Por quê |
|---|---|---|
| `scripts/test-web-e2e.py` | `Ran 1 test in 150,6 s` | Herda `SecurityApiTests.setUpClass` (sobe servidor + banco descartável + migrações) e semeia ~80 POSTs sequenciais para montar o cenário operacional antes de chamar o Playwright. |
| `tests/browser/admin-visual.spec.ts` | `2 passed (2,4 min)` | 9 telas + mapa + modais, em 2 temas × 2 viewports, com `page.goto` e login repetidos e timeouts de 20 s por tela. |
| `scripts/validate.py` | qualquer alteração em `src/web/` | Marcava `web=True` (build de produção) e, no Regression, adicionava o E2E semeado inteiro. |
| `playwright.config.ts` | cada execução | `reuseExistingServer: false` forçava reiniciar `vite preview` na porta fixa 4173. |

Um ajuste visual era, portanto, validado com uma suíte que cria banco, sobe servidor e executa um
roteiro operacional completo — trabalho alheio à mudança.

## Matriz permanente de validação

| Alteração | Validação obrigatória |
|---|---|
| CSS, tokens, sombra, espaçamento, hover/foco, animação | Vite dev/HMR + `npm run visual` na rota afetada; screenshot só quando necessário |
| Componente React (props, estado, renderização) | `npm run visual` no componente + Vitest do arquivo/módulo |
| Regra de negócio (front ou back) | testes unitários relacionados (Vitest/DUnitX) |
| Contrato de API | testes de integração relacionados (`scripts/test-*-api.py`) |
| Interface Delphi VCL | harness Desktop direcionado (quando houver mudança real de DFM/tela) |
| Fechamento de versão, publicação ou pedido explícito | Regression/Full |

O E2E operacional (`test-web-e2e.py`) só entra automaticamente no Regression quando a alteração
pode mudar contrato/fluxo: `src/delphi/**`, fluxo de tablet, `terminals`, `orders` ou `migrations`.
Ajuste visual administrativo não o dispara; para evidência completa de entrega, rode-o
explicitamente (`--suite test-web-e2e.py`) ou no fechamento.

## Ambiente de desenvolvimento persistente

Manter no ar, entre alterações:

1. API de desenvolvimento (idealmente a base de demonstração em `%LOCALAPPDATA%\RhemAliceFood-Demo`,
   porta 8091 — nunca recriar nem limpar).
2. `npm run dev` em `src/web` (Vite em `http://127.0.0.1:5173`, proxy `/v1` para a API).
3. Sessão autenticada reaproveitada dentro da execução do `visual-check` (login uma vez; navegação
   por `pushState`/`popstate`, porque o token vive só em memória).

Proibido no ciclo de ajuste: recompilar Delphi sem alteração Delphi, recriar banco, rodar
migrações, reiniciar serviço, executar `npm install`, gerar build de produção ou reiniciar o Vite
a cada troca de CSS.

## Comandos

```powershell
# Uma vez (ambiente):
npm run dev                      # em src/web, mantido no ar
# credenciais da demo (nunca no repositório):
$env:RHEMALICE_VISUAL_LOGIN = ...
$env:RHEMALICE_VISUAL_PASSWORD = ...   # ou deixe o script ler demo-credentials.txt

# A cada alteração visual:
npm run visual -- --route /admin --component "main" --hover "a[href='/admin/catalogo/produtos']"
npm run visual -- --route /admin/catalogo/produtos --theme both --screenshot ..\..\build\visual
npm run visual -- --route /admin --focus "button" --json

# Atalho orquestrado (não sobe servidor, não cria banco, não compila Delphi):
python scripts\validate.py --profile web-visual --visual-route /admin
python scripts\validate.py --profile web-visual --visual-route /admin --visual-component "main" `
  --visual-theme both --visual-screenshot
```

`npm run visual` aceita: `--route` (repetível), `--component`, `--hover`, `--focus`,
`--theme light|dark|both`, `--viewport LARGURAxALTURA` (repetível), `--screenshot DIR|ARQ.png`,
`--url` e `--json`.

## Limites fixos

- Ação: 5 s. Navegação: 10 s. Execução global: 60 s. Zero nova tentativa automática.
- Não há espera fixa. A estabilidade vem de aguardar os esqueletos sumirem e as animações
  terminarem (`document.getAnimations`), com teto de 3 s.
- Ao exceder o limite: interromper e apresentar o diagnóstico. Nunca aumentar timeout para
  mascarar defeito.
- Máximo de duas tentativas por alteração sem autorização explícita.

## O que o Web-Visual não faz

Não executa fluxo operacional completo, não cria banco nem roda migrações, não compila Delphi,
não roda DUnitX nem Pywinauto, não regride módulos não modificados e não gera dezenas de capturas.
Somente a rota/componente pedidos e, se solicitado, uma captura recortada.

## Preservação dos testes

A economia vem da seleção, nunca da remoção: é proibido apagar testes, enfraquecer asserções ou
mascarar falhas. Toda alteração de comportamento continua exigindo o teste correspondente.
