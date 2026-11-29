# Modelo relacional — Etapa 3

Fonte de autorização: `phase-3-implementation.md` e decisões do responsável.
O esquema aplicado deve ser distinguido do modelo de destino. Não existem
pedidos, vendas ou estados de ocupação neste modelo cadastral.

## Primeiro incremento aplicado

`TProductionMigrations.All` contém a migração imutável `001_organization`.
Ela cria somente estas três tabelas, inicialmente vazias:

| Tabela | Colunas específicas | Integridade |
|---|---|---|
| `economic_groups` | `id`, `name` | GUID global como PK; nomes repetidos permitidos |
| `companies` | `id`, `economic_group_id`, `name` | FK obrigatória para grupo, RESTRICT; UNIQUE `(id,economic_group_id)` |
| `establishments` | `id`, `company_id`, `name`, `cnpj` | FK obrigatória para empresa, RESTRICT; UNIQUE `(id,company_id)`; CNPJ opcional como TEXT |

Todas têm `active` booleano inteiro, `version` inteiro positivo até 2147483647 e
instantes UTC `created_at`/`updated_at`. IDs são UUIDs minúsculos canônicos com 36
caracteres; não representam ordem cronológica. Usar parâmetros SQL para valores.
O índice `(parent_id,id)` correspondente atende os filtros por grupo/empresa.

CNPJ é armazenado sem máscara em 14 posições, com 12 posições alfanuméricas
ASCII e dois DVs numéricos. O domínio aceita formato numérico ou alfanumérico,
valida DV e preserva zeros. SQL valida estrutura; não consulta cadastro fiscal.
Fonte: [manual oficial de DV da Receita/SERPRO](https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/documentos-tecnicos/cnpj/manual-dv-cnpj.pdf).
A unicidade foi posteriormente aprovada pelo responsável: toda a instalação,
inclusive entre empresas e registros inativos. A nova migração 003 cria o índice
único para valores não nulos; não altera o checksum da migração 001.

Nome de exibição é aparado, obrigatório, sem controles e limitado tecnicamente
a 160 unidades UTF-16 no domínio. Não é razão social ou documento fiscal por
inferência. Grupo/empresa não recebem o CNPJ do estabelecimento.

## Modelo de destino das próximas fatias

As tabelas a seguir **não são criadas** pela migração 001. Seus campos e
restrições serão adicionados por novas migrações, com testes de upgrade, após
refinamento da fatia correspondente.

Atualização 3.1: a migração 002 já cria users, sessions, login_attempts,
bootstrap_state, identity_lock, roles, role_permissions, role_bindings,
permissions e audit_events. As tabelas RBAC são estrutura sem poderes comerciais
enquanto os serviços/autorização e endpoints correspondentes não forem entregues.
Memberships, catálogo, preços e salão continuam modelo de destino.

```mermaid
erDiagram
    ECONOMIC_GROUP ||--o{ COMPANY : agrega
    COMPANY ||--o{ ESTABLISHMENT : agrega
    USER ||--o{ COMPANY_MEMBERSHIP : possui
    COMPANY ||--o{ COMPANY_MEMBERSHIP : delimita
    COMPANY_MEMBERSHIP ||--o{ ESTABLISHMENT_MEMBERSHIP : restringe
    ESTABLISHMENT ||--o{ ESTABLISHMENT_MEMBERSHIP : autoriza
    USER ||--o{ SESSION : autentica
    USER ||--o{ ROLE_BINDING : recebe
    ROLE ||--o{ ROLE_BINDING : atribui
    ROLE ||--o{ ROLE_PERMISSION : contem
    PERMISSION ||--o{ ROLE_PERMISSION : identifica
    USER ||--o{ AUDIT_EVENT : origina
    COMPANY ||--o{ CATEGORY : possui
    COMPANY ||--o{ UNIT_OF_MEASURE : possui
    COMPANY ||--o{ PRODUCT : possui
    CATEGORY ||--o{ PRODUCT : classifica
    UNIT_OF_MEASURE ||--o{ PRODUCT : mede
    PRODUCT ||--o{ PRODUCT_IMAGE : ilustra
    PRODUCT ||--o{ PRODUCT_AVAILABILITY : disponibiliza
    ESTABLISHMENT ||--o{ PRODUCT_AVAILABILITY : oferta
    ESTABLISHMENT ||--o{ MENU : possui
    MENU ||--o{ MENU_ITEM : ordena
    PRODUCT ||--o{ MENU_ITEM : referencia
    PRODUCT ||--o{ PRICE : precifica
    ESTABLISHMENT ||--o{ PRICE : delimita
    ESTABLISHMENT ||--o{ ROOM : possui
    ROOM ||--o{ DINING_TABLE : organiza
```

As cardinalidades 1:N representam pertencimento; não exigem criar filhos vazios
ao salvar o pai. Os vínculos de acesso serão explícitos, não herdados de IDs.

### Organização, identidade e segurança — 3.1

- `users`: identidade de login normalizada única na instalação, nome de exibição,
  hash de senha Argon2id, ativo e versão. Sem senha reversível ou padrão.
- `sessions`: hash do token opaco, usuário, emissão, expiração absoluta, último
  uso e revogação. O token bruto nunca é armazenado em SQL ou auditoria.
- `login_attempts`: chave de identidade/origem, janela, contagem e bloqueio UTC.
  Não armazenar a senha tentada; mensagens não distinguem usuário inexistente.
- `permissions`: códigos atômicos dos módulos implementados, sem wildcard implícito.
- `roles`, `role_permissions`: nomes configuráveis e concessões explícitas.
- `installation_role_bindings`: administração da instalação, distinta da leitura
  comercial de todas as empresas. Sem privilégios por nome de perfil.
- `company_memberships`, `establishment_memberships`, `role_bindings`: associar
  usuário a empresa/filial e perfil; FKs compostas impedem filial de outra empresa
  no mesmo vínculo. Não aceitar um contexto só porque o cliente o enviou.
- `bootstrap_state`: guarda única, consumida atomicamente ao criar o primeiro
  administrador em transação. Não é uma conta inicial com senha conhecida.
- `audit_events`: ator quando conhecido, empresa/estabelecimento quando resolvidos,
  ação, recurso, resultado, UTC, request ID e terminal validado quando disponível.
  Sem corpo de requisição, credenciais, tokens ou hashes de senha.

Permissões inicialmente previstas para organização: `groups.read/write`,
`companies.read/write`, `establishments.read/write`; segurança acrescentará as
capacidades que efetivamente implementar. A matriz de perfis será explícita e
não copiará as marcas ilustrativas do mock de permissões.

### Catálogo — 3.2

- `categories(company_id, code/name, active, version)` e
  `units_of_measure(company_id, code, description, active, version)`.
- `products(company_id, code, description, category_id, unit_id, active, version)`;
  sem coluna de preço, estoque, composição ou tributação por suposição.
- `product_availability(company_id, establishment_id, product_id, available)`;
  UNIQUE por estabelecimento/produto; produto e filial da mesma empresa.
- `product_images(company_id, product_id, storage_id, media_type, byte_size,
  width, height, position)`; identificador de armazenamento gerado no servidor.
  Arquivo e metadado precisam de backup/restauração conjunta. Limites, validação
  de conteúdo e orçamento de armazenamento serão fechados na fatia de imagens.

Código e regras de unicidade/hierarquia/obrigatoriedade de categoria/unidade são
baseline a refinar; não inventar uma tabela fiscal de unidades.

### Cardápios e preços — 3.3

- `menus(company_id, establishment_id, channel, name, active, version)`.
- `menu_items(company_id, menu_id, product_id, position, available, version)`.
- `prices(company_id, establishment_id, product_id, channel, valid_from,
  valid_until, amount_minor, currency, active, version)`.

Canal inicial: salão/delivery como contexto de oferta, sem delivery operacional.
Proposta técnica: intervalos UTC semiabertos `[início,fim)`, fim ausente significa
sem término. Não aceitar sobreposição ativa para a mesma chave de resolução.
Nenhum fallback de preço é inferido. Moeda, faixas de almoço/jantar, arredondamento
e resolução de oferta serão documentados antes de implementar a fatia.
Montantes usarão Int64 em centavos ou precisão fixa validada, nunca float.

### Ambientes e mesas — 3.4

- `rooms(company_id, establishment_id, name, position, active, version)`.
- `dining_tables(company_id, establishment_id, room_id, identification,
  capacity NULL, position, active, version)`; UNIQUE ambiente/identificação.

Coordenadas e formato físico são dados de apresentação a refinar; não introduzir
dimensões ou capacidade padrão como regra comercial. Não existem colunas
`occupied`, `reserved`, `order_id` nem estado fictício persistido.

## Isolamento, integridade e concorrência

Resolver escopo em autenticação/autorização no servidor. Mesmo com GUID global,
buscar por `id AND company_id` e, onde aplicável, `establishment_id`. FKs compostas
apontam para pares únicos do mesmo tenant; nunca relacionar apenas por ID quando
isso permitir cruzar o contexto de empresa. Isolamento funcional exige os serviços
e repositórios da 3.1; não está demonstrado apenas por criar as três tabelas.

Atualizar com versão esperada na própria instrução SQL. Zero linhas afetadas não
é sucesso: distinguir fora de escopo/não encontrado de versão obsoleta depois de
autorização. Persistir alteração, incrementos e auditoria na mesma transação.
Não fazer cascade físico de registros referenciados; usar inativação e conferir
ancestrais ativos ao autorizar acesso. Alteração de pai aguarda caso de uso próprio.

Migrações são instruções incorporadas em registros Delphi, conforme ADR-0002,
com número/nome/SHA-256 e transação de lote. Não editar versão aplicada, não
abrir conexão no cliente, não migrar durante construção de formulário.

## Evidências de aceite da primeira fatia

`RhemAliceFood.Organization.Tests.pas` testa CNPJ numérico/alfanumérico, GUIDs,
hierarquia, nomes, versão, FK/RESTRICT, migração repetida, escrita obsoleta e
rollback em SQLite real. Isso não significa CRUD protegido ou telas funcionais
de organização: esses itens pertencem à próxima fatia de segurança/organização.
