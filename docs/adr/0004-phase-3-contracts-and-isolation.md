# ADR-0004: contratos, organização e isolamento da Etapa 3

- **Status:** aceito para os mecanismos técnicos; pendências comerciais identificadas.
- **Data:** 2026-11-28
- **Origem:** autorização da Etapa 3 pelo responsável e `phase-3-implementation.md`.

## Decisões

Preservar monólito modular, Indy loopback, FireDAC e catálogo imutável de migrações
do ADR-0002. Criar a migração `001_organization` sem modificar nenhum checksum
preexistente. A versão 1 dos testes antigos é fixture em bancos independentes,
não uma migração de produção anteriormente publicada.

Implementar primeiro os tipos e o esquema de grupo → empresa → estabelecimento.
GUIDs são emitidos pelo servidor e armazenados em texto minúsculo de 36 caracteres,
sem chaves; GUID vazio é inválido. Nome é de exibição, aparado, sem controles e com
limite técnico de 160 unidades UTF-16. Não impor unicidade de nomes sem requisito.

CNPJ é texto opcional, separado do GUID, canônico em 14 posições. Aceitar a máscara
convencional ou texto cru, normalizar letras ASCII minúsculas e validar DV numérico
pelo algoritmo alfanumérico oficial. Não remover caracteres arbitrários silenciosamente.
Validar DV no domínio; a restrição SQL protege formato, não comprova cadastro real.
Unicidade de CNPJ continua uma decisão comercial a confirmar, sem índice inventado.

Todos os registros possuem `active`, `version`, `created_at` e `updated_at`. A
representação inicial cria registros ativos com versão 1. IDs e vínculos parentais
não são editáveis no contrato inicial. Inativar preserva referências; não há operação
de DELETE ou transferência de organização. Estabelecimento inativo ou ancestral
inativo não pode dar acesso comercial mesmo que a associação do usuário exista.

Aplicar concorrência otimista com ETag forte `"<version>"` e `If-Match` obrigatório
na atualização. O repositório deverá executar UPDATE parametrizado contendo ID,
escopo e versão esperada, incrementar versão e auditar na mesma transação. Nunca
fazer apenas um SELECT seguido de UPDATE sem comparação. Rejeitar ausência com
428 e versão obsoleta com 412. Não usar “último a salvar vence”.

`docs/openapi.json` define o contrato inicial em OpenAPI 3.0.3. Cada operação indica
`implemented` ou `planned`. Somente health está implementado nesta primeira fatia;
documentar uma rota não a instala. Nenhuma rota comercial será publicada sem
autenticação e checagem de permissão/escopo.

Paginar a partir de 1 com tamanho padrão 25 e máximo 100, ordenando pelo GUID;
filtros são literais e parametrizados. A busca inicial é substring sensível a
maiúsculas; uma busca textual mais rica poderá evoluir separadamente. Ausência do
filtro `active` inclui ambos os estados no escopo autorizado. Não há snapshot
garantido entre páginas de requisições distintas durante escritas concorrentes.

O servidor deverá resolver identidade e vínculos da sessão em cada requisição.
Contextos fornecidos por caminho/header são seletores, não provas de permissão.
Negar por padrão e repetir a verificação no serviço e nos repositórios. Recursos
de outro escopo retornam 404 sem revelar sua existência; 403 indica permissão
ausente em um contexto já autorizado. Catálogo e filhos usam chaves estrangeiras
compostas por ID/empresa para impedir ligações cruzadas.

Perfis não têm poderes pelo nome. Permissões atômicas dos módulos efetivamente
implementados serão associadas explicitamente; nenhuma permissão fictícia de
pedidos/caixa será criada a partir do mock de permissões. A administração local
da instalação é distinta do acesso a dados comerciais de cada empresa/filial.

## Limites

A migração inicial cria tabelas vazias. Não há CRUD público, login, usuário inicial
ou dados demonstrativos no banco de produção neste incremento. As próximas fatias
introduzirão segurança, repositórios e telas funcionais nesta ordem. As propostas
de catálogo, imagem, preço e salão no modelo de dados ainda serão refinadas ao
implementar seus respectivos módulos, sem afirmar funcionamento antecipado.

O bootstrap e a recuperação privilegiada serão ferramentas locais de console,
sem endpoint público ou credenciais padrão. O contrato de sessão desktop será
Bearer opaco em memória; o contrato browser permanece condicionado a same-origin,
HTTPS/cookie seguro e CSRF, sem tokens em localStorage.
