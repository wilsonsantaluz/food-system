# Food System

Base de um sistema modular de gestao para uma rede de churrascarias. O foco
desta primeira etapa e estabelecer a arquitetura, a documentacao e projetos
minimos verificaveis, sem presumir regras de negocio ainda nao validadas.

## Requisitos

- Embarcadero Delphi 13 Athens, incluindo o compilador Win32 e o DUnitX
  instalados.
- Node.js e npm.
- Windows para compilar e executar os projetos Delphi desta etapa.

## Estrutura

- `src/delphi/`: API HTTP e dominio Delphi.
- `src/web/`: frontend React, TypeScript, Vite e Vitest.
- `tests/delphi/`: testes de dominio Delphi com DUnitX.
- `docs/`: requisitos, arquitetura, contratos e decisoes tecnicas.
- `scripts/`: scripts de compilacao e teste para Windows.

## Executar a API Delphi

Compile com `scripts\build-delphi.cmd` e execute
`build\delphi\FoodSystem.Server.exe`. A API escuta somente em `127.0.0.1`,
porta `8080`, por padrao; ajuste a porta definindo `FOOD_SYSTEM_API_PORT`.
Pressione Enter no console para encerrar. A rota inicial e `GET /health`.

## Executar o frontend

```powershell
cd src\web
npm install
npm test
npm run build
npm run dev
```

O frontend e apenas uma tela de apresentacao inicial: ainda nao consome a API.

## Executar os testes Delphi

```powershell
scripts\test-delphi.cmd
```

Consulte [docs/requirements.md](docs/requirements.md) e
[docs/roadmap.md](docs/roadmap.md) para escopo e proximos passos. As regras
comerciais e os modulos ainda nao implementados dependem de validacao.
