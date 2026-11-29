# RhemAlice-Food — Guia visual de arquitetura e roadmap

> **Versão 0.1 — 28/11/2026.** Documento de discussão técnica. Requisitos e decisões pendentes não são regras de negócio aprovadas. Consulte também `docs/requirements.md`, `docs/architecture.md`, `docs/business-rules.md`, `docs/database-model.md` e `docs/roadmap.md`.

## Objetivo e escopo

Gestão modular de uma **rede de churrascarias**: cardápio, mesas, comandas, salão, cozinha, PDV, caixa, financeiro, relatórios, delivery, atendimento digital e futura gestão multiunidade. O núcleo e desktop usam **Delphi 13 Athens** (versão atual do repositório). React/PWA para garçons é uma proposta **condicionada à aprovação do cliente**, que exigiu fontes em Delphi.

### Referência funcional observada

Nas capturas do Consumer fornecidas, aparecem menus de Mesas/Comandas, Delivery, Caixa/PDV, Fila de Atendimento, Agendados, Cardápio Digital, Clientes e Bot WhatsApp, além de Produtos, Marketing, Financeiro, Relatórios, Apps e Configurações. São visíveis: abertura de mesa/comanda; responsável e observações; busca de produtos, impressão e pagamento; abertura do caixa com saldo inicial; listagem de pedidos de delivery com status, entregador e pagamentos. A interface do bot anuncia atendimento, notificações e integração com IA. **Não** foi inspecionado o funcionamento interno de todos esses módulos.

Copiar requisitos gerais e padrões operacionais, **não** código, identidade visual ou outros ativos proprietários. O modelo Consumer + MenuDino em nuvem é apenas uma **hipótese** baseada no comportamento descrito; não foi confirmado tecnicamente.

## 1. Arquitetura proposta

```mermaid
flowchart TB
    CENTRAL["Gestão central futura / sincronização / BI"]
    subgraph LOJA["Rede local por estabelecimento"]
      VCL["Desktop administrativo Delphi VCL"]
      GAR["Garçom - React PWA no tablet"]
      KDS["Cozinha / Bar - React KDS"]
      API["API HTTP Delphi independente"]
      CORE["Domain + Application + Infrastructure"]
      DB[("SQLite local via FireDAC")]
      PRINT["Impressão / ACBr futuro"]
      VCL --> API
      GAR --> API
      KDS --> API
      API --> CORE
      CORE --> DB
      CORE --> PRINT
    end
    CENTRAL -. "Sincronização futura, não bloquear operação local" .-> API
```

### Responsabilidades

- **Domain:** entidades, invariantes de negócio confirmadas e abstrações.
- **Application:** casos de uso, transações e orquestração.
- **Infrastructure:** FireDAC, SQLite, migrações, repositórios e integrações.
- **API:** autenticação, autorização, contratos e adaptadores HTTP.
- **Desktop VCL:** interface administrativa; sem regras de negócio e SQL nos formulários.
- **PWA/KDS:** clientes autenticados via API; sem acesso direto ao arquivo de banco.

**Estado atual do repositório:** servidor Delphi inicial com `GET /health` em `127.0.0.1:8090`, frontend React de apresentação, testes básicos. Não presumir API comercial disponível, exposição segura na LAN ou SQLite operacional. Horse depende de validação de versão/licença; integração ACBr é futura.

## 2. Canais e modo quiosque

```mermaid
flowchart LR
  WAITER["PWA Garçom - LAN"] --> LOCAL["API e banco local"]
  ADMIN["Desktop VCL"] --> LOCAL
  KITCHEN["KDS cozinha"] --> LOCAL
  LOCAL -. "Publicação futura" .-> CLOUD["Serviços na nuvem"]
  PUBLIC["Cardápio público"] --> CLOUD
  BOT["WhatsApp / delivery"] --> CLOUD
```

- A PWA pode ser instalada, mas **não impede automaticamente** que o garçom mude de aplicativo.
- Bloqueio efetivo exige modo dedicado/gerenciado Android (Android Enterprise, Lock Task) ou navegador quiosque; fixação simples de tela é apenas parcial.
- PWA em dispositivo real requer origem segura/HTTPS para os recursos de instalação e service worker; estudar certificados e provisionamento na LAN.
- A loja deve vender sem internet **desde que servidor local e Wi-Fi estejam funcionando**. Queda de rede local, reconexão, timeout e pedidos duplicados precisam de especificação.
- Separar interface autenticada do garçom e cardápio público em contratos e permissões.

## 3. Modelo conceitual do salão

```mermaid
erDiagram
    COMPANY ||--o{ BRANCH : possui
    BRANCH ||--o{ DINING_TABLE : define
    DINING_TABLE ||--o{ TABLE_SESSION : recebe
    TABLE_SESSION ||--o{ ORDER : agrupa
    ORDER ||--o{ ORDER_ITEM : contem
    PRODUCT ||--o{ ORDER_ITEM : referencia
    TABLE_SESSION ||--o{ PAYMENT : liquida
    PAYMENT_METHOD ||--o{ PAYMENT : classifica
```

**Este ERD é uma hipótese**, não um schema aprovado. Mesa física, sessão de ocupação, pedido/comanda e recebimento são conceitos diferentes. Armazenar preço efetivamente aplicado no item do pedido; alteração futura de preços não pode mudar a venda histórica.

| Domínio | Entidades candidatas |
|---|---|
| Organização | Company, Branch, User, Role, Permission, Device |
| Cardápio | Category, Product, ProductPrice, Modifier |
| Atendimento | DiningTable, TableSession, Order, OrderItem, Customer |
| Produção | ProductionStation, ProductionTicket, Printer |
| Financeiro | CashSession, CashMovement, Payment, PaymentMethod |
| Integrações | DeliveryOrder, FiscalDocument, AuditLog, OutboxEvent |

## 4. Persistência local

```mermaid
flowchart TB
  VCL["Desktop"] --> API["API única"]
  T1["Tablet 1"] --> API
  TN["Tablet N"] --> API
  KDS["Cozinha"] --> API
  API --> DAL["Application + FireDAC"]
  DAL --> DB[("SQLite local - WAL")]
```

- Não abrir arquivo SQLite por compartilhamento de rede em diversos clientes.
- Avaliar `PRAGMA foreign_keys=ON`, `journal_mode=WAL`, `busy_timeout=5000`; testar política de `synchronous`, backups e restauração.
- Conexões independentes, transações curtas e migrações numeradas.
- Moeda em representação de precisão fixa, escala e arredondamento validados.
- Abstrações de persistência devem preservar possibilidade de Firebird/PostgreSQL futuramente.

## 5. Escopo funcional candidato

| Módulo | Funcionalidades a validar |
|---|---|
| Organização | Empresas, filiais, usuários, permissões, equipamentos |
| Cardápio | Categorias, produtos, adicionais, promoções, preços por horário/filial |
| Salão | Mesas, comandas individuais, observações, transferência, união e divisão de conta |
| Churrascaria | Rodízio, buffet por peso, preços infantis, bebidas e cortesias |
| Produção | Fila por cozinha/bar/churrasqueira, impressoras, KDS |
| Caixa/PDV | Abertura, sangria, suprimento, formas de pagamento, fechamento |
| Financeiro | Contas a pagar/receber, conciliação, relatórios |
| Delivery | Entrega, retirada, cliente, entregador, status |
| Canais digitais | Cardápio público, pedidos, WhatsApp, reservas |
| Gestão central | Consolidado por filial, preços/catálogo compartilhados, sincronização |

## 6. Roadmap visual

```mermaid
flowchart TB
  F1["01 Fundação - em andamento"] --> F2["02 Discovery e persistência"]
  F2 --> F3["03 Cadastros e cardápio"]
  F3 --> F4["04 Salão, rodízio, pedidos e KDS"]
  F4 --> F5["05 Caixa, pagamentos e fiscal"]
  F5 --> F6["06 Financeiro e relatórios"]
  F6 --> F7["07 Delivery, reservas e canais digitais"]
  F7 --> F8["08 Gestão multiunidade e sincronização"]
  F8 --> F9["09 Automação / IA"]
```

A ordem funcional acima é uma proposta detalhada. O **roadmap oficial atual** permanece `docs/roadmap.md`. Cada fase depende de critérios de aceite, testes, decisões aprovadas e levantamento com os operadores.

## 7. UX

- **VCL administrativo:** VCL Styles, frames, ícones coerentes, navegação modular; avaliar WebView2 em dashboards se fontes web forem aceitos.
- **Tablet garçom:** comandos grandes, seleção de mesas, produtos, quantidade, observações, confirmação inequívoca, reconexão.
- **Produção:** painel KDS, tickets separados por estação e status explícitos.
- **Caixa:** permissão, confirmação e auditoria em cancelamentos, sangrias, descontos e fechamento.

## 8. Perguntas para validação com o cliente

1. Delphi é exigido em **todas as interfaces** ou só no backend e desktop?
2. Número de churrascarias, garçons, tablets, caixas, impressoras e simultaneidade por unidade?
3. Rodízio, buffet por peso, à la carte, eventos, taxas e regras infantis?
4. Servidor local, gestão do Wi-Fi, TLS e certificados, contingência e backup?
5. Cancelamentos, divisão/transferência de mesa, descontos, cortesias e autorizações?
6. Balanças, impressoras ESC/POS, fiscal ACBr, adquirentes, WhatsApp, delivery?
7. Isolamento por filial, preços centralizados, política de sincronização e LGPD?

## 9. Critérios de aceite iniciais

- API executa independente da UI.
- Clientes jamais conectam diretamente ao SQLite.
- Migrações, autenticação e transações têm testes antes do uso operacional.
- Protótipo PWA testado em **tablet real** com quiosque e reconexão.
- Não confundir `GET /health` com prontidão de negócio.
- Regra comercial pendente não pode ser implementada como se estivesse aprovada.
- Preservar `AGENTS.md` e documentação técnica atual; mudanças de decisões exigem ADR.

---
**Fontes de alinhamento:** `AGENTS.md`, `README.md`, `INITIAL.md`, `docs/requirements.md`, `docs/architecture.md`, `docs/business-rules.md`, `docs/database-model.md`, `docs/design-system.md`, `docs/roadmap.md`. Diagramas são autorais e conceituais.
