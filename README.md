# Food System

Base de um sistema modular de gestao para uma rede de churrascarias. O foco
da fase 2 e preparar persistencia, infraestrutura HTTP e demonstracao visual,
sem presumir regras de negocio ainda nao validadas.

## Requisitos

- Embarcadero Delphi 13 Athens, incluindo o compilador Win32 e o DUnitX
  instalados.
- Node.js e npm.
- Windows para compilar e executar os projetos Delphi desta etapa.

## Estrutura

- `src/delphi/`: Domain, Application, Infrastructure e adaptador API Delphi.
- `src/web/`: frontend React, TypeScript, Vite e Vitest.
- `tests/delphi/`: testes de dominio Delphi com DUnitX.
- `docs/`: requisitos, arquitetura, contratos e decisoes tecnicas.
- `scripts/`: scripts de compilacao e teste para Windows.

## Executar a API Delphi

Compile com `scripts\build-delphi.cmd` e execute
`build\delphi\FoodSystem.Server.exe`. A API escuta somente em `127.0.0.1`,
porta `8080`, por padrao; ajuste a porta definindo `FOOD_SYSTEM_API_PORT`.
Pressione Enter no console para encerrar. A rota inicial e `GET /health`.

Antes de abrir a porta, o servidor cria o banco e valida o historico de migracoes.
O padrao e `%LOCALAPPDATA%\FoodSystem\food-system.sqlite3`; use
`$env:FOOD_SYSTEM_DATA_DIR = 'C:\Dados\FoodSystem'` para mudar o diretorio.
O caminho deve ser absoluto e gravavel pelo usuario do processo. Falha na
configuracao, conexao ou migracao encerra a inicializacao com codigo 1.
O banco possui somente `schema_migrations`, sem tabelas comerciais aprovadas.
Nao executar migracoes simultaneamente em varias instancias.

## Executar o frontend

```powershell
cd src\web
npm install
npm test
npm run build
npm run dev
```

O frontend e um laboratorio responsivo com mesas/produtos ficticios, filtro de
exemplos, estados vazios e componentes visuais. Ainda nao consome a API.
Use o botao de tema no cabecalho para alternar claro/escuro; a preferencia fica
no navegador. Cores e espacamentos ficam em `src/web/src/styles.css`.
O desktop VCL ainda nao existe; nao ha selecao de estilo desktop implementada.

## Executar os testes Delphi

```powershell
scripts\test-delphi.cmd
powershell -NoProfile -File scripts\test-api.ps1
```

Consulte [docs/requirements.md](docs/requirements.md) e
[docs/roadmap.md](docs/roadmap.md) para escopo e proximos passos. As regras
comerciais e os modulos ainda nao implementados dependem de validacao.

O teste de API exige compilacao previa, inicia o Indy em porta loopback e banco
temporarios, valida respostas HTTP e encerra o processo. Os testes de persistencia
usam SQLite real com fixtures descartaveis, sem dados de clientes.
Dependencias ja instaladas permitem testes/build locais sem acesso a servicos
externos; uma instalacao inicial do npm exige o cache ou acesso ao registro.

Consulte [ADR-0002](docs/adr/0002-sqlite-unit-of-work-migrations.md) para o formato
das migracoes e seus limites, [design system](docs/design-system.md) para temas e
[proposta de seguranca](docs/security-proposal.md) para as decisoes pendentes.
