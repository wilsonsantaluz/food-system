# RhemAlice-Food

Plataforma modular de gestão e atendimento para o setor de alimentação (food service), destinada a restaurantes, churrascarias, pizzarias, hamburguerias, bares, cafeterias, lanchonetes e operações com múltiplas unidades.

O projeto centraliza catálogo, cardápios, comandas, produção, caixa e operação fiscal, com atendimento presencial, balcão, retirada e delivery. A evolução inclui autoatendimento por tablet na mesa, mobilidade para garçons e painéis de produção.

**Estado:** desenvolvimento ativo e validação comercial. Instalação local Windows como prioridade, com evolução planejada para SaaS.

## Funcionalidades

| Módulo | Escopo | Estado |
| --- | --- | --- |
| Organização | Empresas, estabelecimentos, usuários, perfis e permissões | Implementado |
| Catálogo | Produtos, categorias, unidades, imagens, preços, disponibilidade e cardápios | Implementado |
| Salão | Ambientes, mesas e comandas | Implementado |
| Pedidos | Salão, balcão, retirada, delivery, complementos e observações | Implementado |
| Caixa | Abertura, suprimento, sangria, recebimentos, troco e fechamento | Implementado |
| Pagamentos | Formas cadastráveis, divisão de conta e pagamento por item | Implementado; integração bancária pendente |
| Clientes | Cadastro, endereços, limite de crédito e fiado | Implementado (Desktop e API) |
| Produção | Setores, limites de atenção/crítico, KDS, fila ESC/POS e reimpressão | Implementado; validação física pendente |
| Fiscal | Configuração tributária, certificado e integração ACBr/NFC-e | Integração em desenvolvimento/validação; homologação SEFAZ pendente |
| Web | PDV, salão, KDS, painel público e rastreamento | Implementado e validado por testes automatizados |
| Autoatendimento | PWA, sessão do garçom, cardápio, carrinho, acompanhamento, chamados e conta | Implementado e validado por testes automatizados; aparelho físico pendente |
| TEF e Pix | Pinpad, adquirentes, cobrança dinâmica e conciliação | Planejado |
| Garçom e KDS | Atendimento móvel, painel digital de produção e entrega parcial | Implementado e validado por testes automatizados; aparelho físico pendente |

Implementação não equivale a homologação comercial. Consulte os relatórios de progresso para o estado dos testes e das validações externas.

### Estado da entrega (Fase H, 2026-12-04)

- **Implementado e validado por testes automatizados:** fluxo de mesa 9.7/9.9, cardápio/carrinho
  idempotente, acompanhamento de produção (inclusive entrega parcial), chamados, conta, painel
  público, rastreamento por token, configuração Desktop do painel e da produção, comprovante não
  fiscal com QR e build PWA.
- **Validado em ambiente instalado (Windows PowerShell 5.1):** instalação limpa, serviço com
  delayed-auto, HTTP.sys/URL ACL, HTTPS/CA, firewall, atualização com serviço em execução e
  desinstalação preservando banco/configuração/imagens.
- **Validado em equipamento físico:** pendente para Chrome Android/PWA instalada/quiosque,
  iOS/iPadOS, impressora térmica, QR em papel e TV.
- **Aguardando homologação externa:** SEFAZ real, certificado/CSC reais, TEF/Pix e operação fiscal
  assistida. A NFC-e foi validada apenas com SEFAZ simulada.
- **Release candidata 0.9.28 preparada localmente**, não publicada nem declarada homologada.
  Limitações e checklists em [`docs/homologation/`](docs/homologation/); notas em
  [`docs/release-0.9.28.md`](docs/release-0.9.28.md).
- **Planejado:** rastreamento fora da rede local, envio do link por mensageria, impressão
  automática do comprovante no fechamento e integrações bancárias.

O comprovante de acompanhamento é **não fiscal** e não substitui a NFC-e. Nenhum QR de rastreamento
é o QR fiscal.

## Arquitetura

Monólito modular com API REST centralizada. Nenhum cliente acessa diretamente o banco de dados.

```mermaid
flowchart TB
    VCL["Desktop VCL · gestão e caixa"]
    WEB["React · operação web"]
    TAB["PWA · tablet por mesa (em evolução)"]
    MOB["Garçom / KDS (planejados)"]
    VCL --> HTTP
    WEB --> HTTP
    TAB --> HTTP
    MOB --> HTTP
    subgraph SERVER["RhemAliceFood.Server · Windows Service"]
        HTTP["Horse 3 / HTTP.sys"]
        HTTP --> STATIC["Middleware de arquivos estáticos · React"]
        HTTP --> API["Controllers REST"]
        API --> APP["Application · serviços e casos de uso"]
        APP --> DOMAIN["Domain · entidades e regras"]
        APP --> INFRA["Infrastructure · repositórios e integrações"]
    end
    INFRA --> DB[("Firebird 5 Embedded")]
    INFRA --> FISCAL["ACBr · NFC-e / SEFAZ"]
    INFRA --> QUEUE["Fila de produção e impressão"]
    QUEUE --> VCL
```

### Tecnologias

| Camada | Tecnologia |
| --- | --- |
| Backend | Delphi 13 Florence (Win32), Horse 3, HTTP.sys |
| Desktop | Delphi VCL, componentes Rhem, formulários e frames DFM |
| Persistência | Firebird 5 Embedded, FireDAC, Trysil ORM e migrações versionadas |
| Web | React 19, TypeScript, Vite; PWA em evolução |
| Fiscal | ACBr trunk2 r49437, schemas XML, criptografia Windows |
| Segurança | libsodium/Argon2id, sessões, permissões, auditoria |
| Testes | DUnitX, Python (integração HTTP), Vitest e Playwright |

A arquitetura mantém regras de negócio no servidor, valores monetários em centavos inteiros e isolamento por empresa/estabelecimento. A persistência combina repositórios especializados e recursos declarativos existentes.

### Modelo conceitual

```mermaid
erDiagram
    EMPRESA ||--o{ ESTABELECIMENTO : possui
    EMPRESA ||--o{ PRODUTO : cadastra
    EMPRESA ||--o{ CLIENTE : cadastra
    ESTABELECIMENTO ||--o{ AMBIENTE : organiza
    AMBIENTE ||--o{ MESA : contem
    ESTABELECIMENTO ||--o{ CARDAPIO : publica
    CARDAPIO ||--o{ ITEM_CARDAPIO : oferece
    PRODUTO ||--o{ ITEM_CARDAPIO : referencia
    ESTABELECIMENTO ||--o{ COMANDA : registra
    MESA o|--o{ COMANDA : atende
    COMANDA ||--o{ ITEM_PEDIDO : inclui
    PRODUTO ||--o{ ITEM_PEDIDO : referencia
    COMANDA ||--o{ PAGAMENTO : recebe
    ESTABELECIMENTO ||--o{ CAIXA : opera
    CAIXA o|--o{ PAGAMENTO : contabiliza
    COMANDA ||--o{ DOCUMENTO_FISCAL : origina
```

Diagrama conceitual simplificado; não representa todas as tabelas, chaves ou restrições físicas.

## Fluxo de atendimento

```mermaid
flowchart TD
    A["Salão / balcão / retirada / delivery"] --> B["Abrir comanda"]
    B --> C["Selecionar produtos e complementos"]
    C --> D["Validar preço e disponibilidade na API"]
    D --> E["Registrar itens"]
    E --> F["Enviar à produção por setor"]
    F --> G{"Mais itens?"}
    G -- Sim --> C
    G -- Não --> H["Conferir e fechar conta"]
    H --> I["Receber no caixa / fiado autorizado"]
    I --> J{"Conta quitada?"}
    J -- Não --> I
    J -- Sim --> K["Finalizar comanda"]
    K --> L["Fluxo fiscal se habilitado"]
```

## Autoatendimento por mesa (evolução planejada)

Cada tablet será vinculado a uma mesa existente, com identidade própria e revogável, sem login administrativo do consumidor. O catálogo, os preços, os complementos e as comandas serão compartilhados com o Desktop.

```mermaid
sequenceDiagram
    actor F as Funcionário
    participant D as Desktop
    participant T as Tablet PWA
    participant A as API
    participant P as Produção
    F->>D: Cadastrar terminal e gerar código
    D->>A: Solicitar pareamento
    F->>T: Informar código temporário
    T->>A: Parear dispositivo
    A-->>T: Identidade e contexto da mesa
    T->>A: Consultar cardápio
    A-->>T: Produtos e preços vigentes
    T->>A: Confirmar carrinho com idempotência
    A->>P: Registrar envio à produção
    A-->>T: Confirmar pedido
    T->>A: Consultar consumo e solicitar conta
    D->>A: Receber e encerrar comanda
    A-->>T: Encerrar atendimento e limpar contexto
```

O fluxo acima é a arquitetura-alvo, não uma declaração de que todas as etapas já estão disponíveis. A PWA deverá operar em HTTPS confiável, com cache restrito a recursos seguros, sem fila offline de pedidos e sem acesso administrativo.

## Implantação local

O objetivo é uma instalação autocontida em um computador Windows comum, sem exigir Node.js, Nginx, IIS, Docker ou um servidor Firebird separado no cliente.

```mermaid
flowchart LR
    subgraph LAN["Rede local do estabelecimento"]
        T["Tablets e celulares"]
        D["Desktop VCL"]
        subgraph PC["Computador servidor Windows"]
            S["Serviço Horse / HTTP.sys"]
            W["Build estático React"]
            B[("Firebird Embedded")]
            S --> W
            S --> B
        end
        T --> S
        D --> S
    end
    S -. "Integrações externas quando necessárias" .-> EXT["SEFAZ / provedores de pagamento"]
```

O middleware `TApiPipeline.StaticFiles` já publica o build React pelo próprio servidor, com fallback SPA e separação das rotas REST. Node.js e Vite são necessários apenas para desenvolvimento e build.

HTTPS nativo via HTTP.sys é a opção preferencial a investigar; o suporte do provider Horse, a confiança dos certificados nos tablets e a automação do instalador ainda precisam ser validados. Um proxy reverso é uma alternativa, não uma dependência obrigatória.

### Configuração de exemplo

Arquivo `RhemAliceFood.Server.ini` ao lado do executável:

```ini
[Server]
DataDir=C:\ProgramData\RhemAliceFood
Bind=0.0.0.0
Port=8090
AllowedHosts=192.168.0.10,servidor-pdv
AllowedOrigins=
WebRoot=C:\RhemAliceFood\web
TrustProxy=false
```

Copie o conteúdo de `src/web/dist` para o diretório configurado em `WebRoot`. O endereço HTTP de exemplo é destinado a testes controlados; utilize HTTPS confiável para credenciais e operação em produção. Configure firewall, URL ACL e hosts permitidos conforme [implantação](docs/deployment.md).

## Desenvolvimento

### Requisitos

- Windows e Delphi 13 Florence com compilador Win32 e DUnitX.
- Node.js e npm para o frontend.
- Python para scripts e testes de integração.
- Dependências nativas nas versões fixadas pelo projeto.

Prepare a máquina de desenvolvimento com o RAD Studio fechado:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1
```

Consulte [dependências e licenças](dependencies/THIRD-PARTY.md) e [implantação](docs/deployment.md) para os detalhes.

### Backend e Desktop

```powershell
scripts\build-delphi.cmd
build\delphi\RhemAliceFood.Server.exe
```

Em outro terminal:

```powershell
build\delphi\RhemAliceFood.Desktop.exe
```

Por padrão, a API utiliza `127.0.0.1:8090`. Verifique `GET /health`. O Desktop também pode iniciar o servidor local automaticamente.

O banco Firebird é criado e migrado pelo servidor. O diretório padrão é `%LOCALAPPDATA%\RhemAliceFood` no console ou `%ProgramData%\RhemAliceFood` como serviço. Variáveis `RHEMALICE_FOOD_*` sobrescrevem o INI.

Para criar o primeiro administrador, utilize o assistente local do Desktop ou o comando `AdminTool bootstrap` no mesmo ambiente de dados. Não existem credenciais padrão. O comando `AdminTool sample` carrega dados fictícios opcionais de demonstração; utilize um banco de teste.

### React

```powershell
cd src\web
npm ci
npm run dev
```

A API Delphi deve estar em execução. O Vite utiliza proxy local para a API; ajuste `RHEMALICE_FOOD_API_PORT` se necessário.

```powershell
npm test
npm run build
npm run test:browser
```

O build de produção fica em `src/web/dist`.

### Testes Delphi e API

```powershell
scripts\test-delphi.cmd
python scripts\test-contracts.py
python scripts\test-security-api.py
python scripts\test-server-infra.py
python scripts\test-orders-api.py
python scripts\test-cash-api.py
```

As demais suítes estão em `scripts/test-*.py`. Utilize bancos descartáveis e builds isolados; nunca execute testes destrutivos sobre dados de clientes. Faça backup antes de atualizar o schema de uma instalação existente.

## Estrutura do repositório

```text
src/
  delphi/
    Domain/
    Application/
    Infrastructure/
    Api/
    Bootstrap/
    desktop/
  web/
tests/
  delphi/
scripts/
dependencies/
docs/
  architecture/
  adr/
  proposals/
  ui-mockups/
```

## Roadmap

```mermaid
flowchart LR
    A["Base comercial e caixa"] --> B["Fiscal · homologação pendente"]
    A --> C["PWA · infraestrutura e pareamento"]
    C --> D["Cardápio e pedidos na mesa"]
    D --> E["Consumo e solicitações"]
    E --> F["Implantação e testes Android"]
    F --> G["Garçom e KDS"]
    B --> H["TEF / Pix e conciliação"]
    G --> I["Gestão web ampliada / SaaS"]
    H --> I
```

Prioridades atuais: autoatendimento integrado ao fluxo de pedidos existente, cadastro visual de clientes, homologação fiscal e simplificação da instalação. Integrações TEF/Pix dependem da escolha dos provedores e da validação com equipamentos e credenciais reais.

## Documentação

- [Requisitos](docs/requirements.md) e [regras de negócio](docs/business-rules.md)
- [Arquitetura](docs/architecture.md) e [ADRs](docs/adr/)
- [Guia de desenvolvimento de módulos](docs/architecture/module-development-guide.md)
- [Progresso técnico](docs/architecture/progress.md) e [passagem entre fases](docs/architecture/phase-handoff.md)
- [Contrato OpenAPI](docs/openapi.json)
- [Implantação, configuração e backup](docs/deployment.md)
- [Design system](docs/design-system.md) e [referências visuais](docs/ui-mockups/)
- [Instruções de desenvolvimento](AGENTS.md)
- [Dependências de terceiros](dependencies/THIRD-PARTY.md)
