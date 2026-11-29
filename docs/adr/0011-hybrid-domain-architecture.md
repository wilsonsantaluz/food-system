# ADR-0011: arquitetura híbrida — agregados explícitos e motor declarativo temporário

- **Status:** aceito (decisão D1 do responsável, 2026-11-29)
- **Data:** 2026-11-29
- **Revisa:** ADR-0008 (parcialmente; ver "Impacto sobre ADRs anteriores")
- **Origem:** `docs/architecture/assessment.md` (achados D-01, D-02, D-04, D-06)

## Contexto

O ADR-0008 trata nove cadastros por um motor guiado por metadados (`TResourceRule`).
Ele funciona e está coberto por testes de API. Porém, não existem tipos de domínio
para os conceitos com regras próprias. As regras específicas entram no validador
genérico por nome (`ARule.Route = 'prices'`, `Field.Name <> 'capacity'`). O record de
domínio também carrega metadados de tabela, rota e permissão. Pedidos (D9, ainda
sem requisitos) vão referenciar produtos e preços como tipos.

## Decisão

### 1. Classificação dos cadastros

| Recurso (rota) | Tabela | Destino | Justificativa |
|---|---|---|---|
| `economic-groups`, `companies`, `establishments` | `economic_groups`, `companies`, `establishments` | **Agregados** (piloto, Fase 3) | já têm entidade; três tipos com regras distintas |
| `products` (+ imagens) | `products`, `product_images` | **Agregado `Product`** | código único, referências obrigatórias, limite de 5 imagens |
| `prices` | `prices` | **Agregado `Price`** | vigência `[início, fim)`, não sobreposição, montante em centavos |
| `menus` | `menus` | **Agregado `Menu`** | canal, pertencimento à filial |
| `menu-items` | `menu_items` | **Agregado `MenuItem`** (referencia `Menu` por ID) — confirmar na Fase 5 | a API o versiona de forma independente (ETag próprio); a única invariante entre itens (produto único por cardápio) é índice único no banco |
| `categories`, `units` | `categories`, `units` | motor declarativo (temporário) | só validação de campos |
| `product-availability` | `product_availability` | motor declarativo (temporário) | sinalizador simples; a semântica "sem registro = disponível" fica na consulta `menu-view` |
| `rooms`, `tables` | `rooms`, `dining_tables` | motor declarativo (temporário) | cadastro físico; `DiningTable` vira agregado quando o atendimento tiver requisitos aprovados (D9) |

Um cadastro sai do motor quando ganha comportamento além da validação de campos,
participa de invariante entre registros ou passa a ser referenciado por um fluxo
operacional aprovado.

### 2. Regras de convivência

1. **Um único escritor por tabela.** Quando um recurso migra, sua entrada sai de
   `TResourceCatalog.All` na mesma fatia em que o novo repositório passa a gravar a
   tabela. Não há período com dois caminhos de escrita.
2. **Contratos preservados.** A migração não pode alterar rotas, nomes de campos JSON,
   códigos de status e erro, ETag/If-Match, paginação, busca (`instr` sobre `lower`),
   ordenação por lista branca nem filtros. Exemplos de código: `invalid_field:<campo>`,
   `required_field:<campo>`, `inactive_reference:<campo>`, `invalid_reference`,
   `duplicate_record`, `price_overlap`. Antes de migrar, testes de caracterização
   fixam o comportamento atual (ver a matriz de regressão).
3. **Defesa em profundidade no banco permanece.** FKs compostas por empresa e filial,
   `CHECK`, índices únicos e o gatilho de sobreposição de preço continuam valendo.
   As regras passam a existir também no domínio, sem deixar o banco.
4. **Referências entre agregados apenas por identificador** (`TEntityId`). A
   conferência de referência ativa é uma leitura na mesma transação, preservando a
   regra atual: uma referência *mantida* numa alteração pode estar inativa
   (`TRecordRepository.CheckReferences`).
5. **Leituras compostas** (`menu-view`, `catalog-summary`, listagens) são serviços de
   consulta que retornam DTOs, sem reconstruir agregados.
6. **Saneamento do motor (achado D-02)** antes da primeira migração da Fase 5, sem
   mudar comportamento:
   - `Table`, `OrderBy` e `SearchField` passam a um mapeamento na Infrastructure;
   - `Route` e `Permission` passam à Application/API;
   - no domínio ficam só os campos e as regras.

### 3. Forma das entidades

- Entidades e Value Objects são **advanced records** com campos privados, construtores
  `New`/`Restore` validados e operações que retornam um novo valor (estilo já usado em
  `TOrganizationEntity.Change`). Não converter records em classes por preferência de
  ORM. Se um ORM for aprovado na Fase 2, ele terá de mapear para esses tipos por
  configuração externa ou mapeadores explícitos.
- Records não têm dono: não há transferência de posse nem `Free` de entidades.
- **Dinheiro:** centavos `Int64`. `TMoney` encapsula o valor sem mudar a representação
  persistida (`amount_cents INTEGER`) nem a JSON (`amount_cents` inteiro).
  Arredondamento e operações além de soma/comparação só com regra aprovada.
- Nenhum atributo, herança ou unit de framework de persistência no domínio.

### 4. Fora do escopo

Pedidos, pagamentos, estoque e fiscal não são modelados (D9, D10). Não são criadas
units vazias para esses módulos.

## Impacto sobre ADRs anteriores

- **ADR-0008**: continua válido para `categories`, `units`, `product-availability`,
  `rooms` e `tables` enquanto estiverem no motor. A frase "Um cadastro novo é uma
  entrada no catálogo de regras" deixa de ser a regra geral: um cadastro novo com
  comportamento é um agregado. Autorização por vínculo, escopo pela rota, imagens e
  disponibilidade permanecem como estão. A implementação da autorização passa a ser
  descrita no ADR-0013 e em `docs/architecture/target-architecture.md` § 5.
- **ADR-0004**: contratos, versão otimista e paginação inalterados.

## Consequências

- Há mais tipos e testes de domínio por módulo migrado, em troca de regras localizadas
  e testáveis sem banco.
- Durante a transição convivem dois estilos. A regra 2.1 impede caminhos de escrita
  concorrentes.
- Cada migração da Fase 5 é uma fatia própria, com testes de caracterização antes e
  os mesmos testes de API depois.
