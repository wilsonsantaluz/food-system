# RhemAlice-Food

Base de um sistema modular de gestao para uma rede de churrascarias. O foco
da fase 2 e preparar persistencia, infraestrutura HTTP e demonstracao visual,
sem presumir regras de negocio ainda nao validadas.

## Requisitos

- Embarcadero Delphi 13 Athens, incluindo o compilador Win32 e o DUnitX
  instalados.
- Node.js e npm.
- Windows para compilar e executar os projetos Delphi desta etapa.

## Estrutura

- `src/delphi/`: Domain, Application, Infrastructure, API e cliente Desktop VCL.
- `src/web/`: frontend React, TypeScript, Vite e Vitest.
- `tests/delphi/`: testes de dominio Delphi com DUnitX.
- `docs/`: requisitos, arquitetura, contratos e decisoes tecnicas.
- `scripts/`: scripts de compilacao e teste para Windows.

## Executar a API Delphi

Compile com `scripts\build-delphi.cmd` e execute
`build\delphi\RhemAliceFood.Server.exe`. A API escuta somente em `127.0.0.1`,
porta `8090`, por padrao; ajuste a porta definindo `RHEMALICE_FOOD_API_PORT`.
Pressione Enter no console para encerrar. A rota inicial e `GET /health`.

Antes de abrir a porta, o servidor cria o banco e valida o historico de migracoes.
O padrao e `%LOCALAPPDATA%\RhemAliceFood\rhemalice-food.sqlite3`; use
`$env:RHEMALICE_FOOD_DATA_DIR = 'C:\Dados\RhemAliceFood'` para mudar o diretorio.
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
Para validar em navegador, instale o Chrome e execute `npm run build` seguido de
`npm run test:browser`. Playwright usa o navegador ja instalado, sem baixar outro.
As capturas e o relatorio ficam em `build/evidence`, fora do versionamento.

## Executar o administrativo VCL

```powershell
scripts\build-delphi.cmd
build\delphi\RhemAliceFood.AdminTool.exe bootstrap   # uma vez: cria o primeiro administrador
build\delphi\RhemAliceFood.AdminTool.exe sample      # opcional: dados FICTICIOS de exemplo
build\delphi\RhemAliceFood.Server.exe                # API local (porta RHEMALICE_FOOD_API_PORT, padrao 8090)
build\delphi\RhemAliceFood.Desktop.exe               # tela de acesso -> dashboard
```

O projeto-fonte e `src/delphi/RhemAliceFood.Desktop.dpr`. Todas as telas sao formularios
ou frames com `.dfm` (abra no designer); os frames ficam embutidos em `PanelHost` do
formulario principal. Os icones ficam em `RhemAliceFood.Desktop.Icons.dfm`
(`scripts\generate-icons.cmd` regenera a partir de `scripts\icons.py`).
O script de build compila o manifesto em `build/delphi/RhemAliceFood.Desktop.res`;
na IDE, preserve esse diretorio no caminho de recursos.

O comando `sample` carrega um restaurante de exemplo (empresa, 2 filiais, catalogo,
cardapios de salao/delivery, precos, ambientes e mesas) como migracao versionada com
historico proprio (`sample_migrations`). Repetir nao duplica. Nao cria usuarios.

Estilos: Glow (padrao), Windows Modern e Windows Modern Dark sao copiados do Redist do
Delphi para `build/delphi/styles`. O botao de tema alterna claro/escuro; o combo aplica
qualquer estilo instalado. A preferencia fica em `%LOCALAPPDATA%\RhemAliceFood\Desktop	heme.txt`.

### Primeiro acesso da Etapa 3

Prepare a biblioteca nativa e compile. No mesmo ambiente/caminho de dados do
servidor, execute `build\delphi\RhemAliceFood.AdminTool.exe bootstrap` e siga os
prompts locais para confirmar, informar login/nome e repetir uma senha propria.
Nao ha credencial padrao. Senhas novas tem minimo de 15 caracteres e maximo de
1024 bytes UTF-8; nunca passe senha por argumento de comando.

Inicie a API e abra **Acesso** no menu VCL. Login, verificacao da propria sessao
e logout usam a API real, em segundo plano. O token fica somente em memoria;
fechar o desktop o descarta, mas nao garante revogacao no servidor em um
encerramento abrupto. Logout offline informa que a revogacao nao foi confirmada.
Dashboard/listagem/formulario de exemplo continuam demonstrativos.

Recuperacao emergencial da conta inicial: `build\delphi\RhemAliceFood.AdminTool.exe recover`.
Exige permissao Windows sobre o banco e confirmacao local explicita; redefine
a senha, reativa a conta inicial e revoga suas sessoes. Nao e uma rota publica
nem substitui a gestao de usuarios/perfis que sera entregue na proxima fatia.

Sessoes: 8h absolutas e 30min ociosas. `RHEMALICE_FOOD_SESSION_ABSOLUTE_SECONDS` e
`RHEMALICE_FOOD_SESSION_IDLE_SECONDS` permitem reduzir esses limites (minimo 60s,
ociosidade menor ou igual ao absoluto), sem exceder os valores aprovados.
Cinco falhas por identidade/origem em 15min geram espera de 15min. Nenhuma
integracao browser ou acesso externo foi habilitado nesta fatia.

## Executar os testes Delphi

```powershell
powershell -NoProfile -File scripts\prepare-sodium.ps1
scripts\test-delphi.cmd
powershell -NoProfile -File scripts\test-api.ps1
powershell -NoProfile -File scripts\test-desktop.ps1
python scripts\test-security-api.py
powershell -NoProfile -File scripts\test-desktop.ps1 -Security
python scripts\test-contracts.py
```

Consulte [docs/requirements.md](docs/requirements.md) e
[docs/roadmap.md](docs/roadmap.md) para escopo e proximos passos. As regras
comerciais e os modulos ainda nao implementados dependem de validacao.

O teste de API exige compilacao previa, inicia o Indy em porta loopback e banco
temporarios, valida respostas HTTP e encerra o processo. Os testes de persistencia
usam SQLite real com fixtures descartaveis, sem dados de clientes.
O teste desktop requer sessao Windows interativa, verifica a aplicacao VCL aberta,
usa configuracao/bancos temporarios isolados e salva capturas somente da janela
da aplicacao. Os scripts compilam e executam as suites existente e Desktop.
Dependencias ja instaladas permitem testes/build locais sem acesso a servicos
externos; uma instalacao inicial do npm exige o cache ou acesso ao registro.

Consulte [ADR-0002](docs/adr/0002-sqlite-unit-of-work-migrations.md) para o formato
das migracoes e seus limites, [design system](docs/design-system.md) para temas e
[proposta de seguranca](docs/security-proposal.md) para as decisoes pendentes.
O [relatorio da Etapa 2.1](docs/phase-2.1-report.md) registra evidencias e limitacoes;
o [plano da Etapa 3](docs/phase-3-planning.md) prepara o refinamento dos cadastros.

A Etapa 3 adiciona testes Argon2id. Prepare a libsodium uma vez antes da suite:
o script usa Git e MSBuild/VC v143 ja instalado, verifica o commit oficial fixado
e compila a DLL Win32 em `build/delphi`, com licenca e manifesto de build.
Nao baixa bibliotecas em runtime. Veja [dependencias nativas](dependencies/THIRD-PARTY.md).
`build/delphi/RhemAliceFood.CryptoProbe.exe` mede o custo local sem imprimir segredos.
