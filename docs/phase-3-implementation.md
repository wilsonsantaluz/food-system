# Etapa 3 — Implementação incremental
Diretriz de implementação solicitada pelo responsável pelo projeto em 28/11/2026. Validar detalhes comerciais ainda não definidos com ele; não interpretar exemplos como requisitos fiscais. Ler AGENTS.md, phase-3-planning.md, security-proposal.md e ADRs. Registrar decisões e atualizar requisitos antes de cada fatia.

## 3.0 Contratos
- Grupo econômico 1:N empresas 1:N estabelecimentos; GUIDs globais; CNPJ do estabelecimento separado da chave, normalizado e validado quando informado. Operação local independente por unidade, sem sincronização nesta etapa. Definir campos, unicidade, escopo e exemplos de aceite. Catálogo compartilhado por empresa, disponibilidade por filial; não compartilhar entre empresas automaticamente.
- Definir OpenAPI, paginação, filtros, erros JSON/request ID, concorrência otimista, inativação de registros referenciados, transações e migrações imutáveis. Não alterar checksums existentes.
## 3.1 Organização e segurança
- Implementar bootstrap local de primeiro administrador, de uso único, sem credenciais padrão; proteger contra corrida e acesso remoto. Usuário com identidade local à instalação, vínculos explícitos empresa/filial e RBAC configurável por permissões atômicas. Negar por padrão, validar contexto no servidor e serviços/repositórios; nunca confiar em filial fornecida pelo cliente. Perfis iniciais sugeridos administrador, gerente, caixa, garçom, cozinha; conceder somente permissões dos módulos implementados e documentar matriz.
- Validar biblioteca Argon2id mantida, licença e compatibilidade Delphi; salt único, parâmetros medidos, sem fallback inseguro. Se indisponível, bloquear entrega de autenticação e solicitar decisão. Sessões opacas aleatórias revogáveis, armazenar hash do token, expiração absoluta e ociosa configuráveis, logout, limitação de tentativas; propor valores e política de recuperação para aprovação. Não registrar segredos. Auditoria de alterações e negações relevantes com ator, filial, UTC, terminal quando disponível e request ID; definir retenção antes de produção.
- Indy permanece loopback. Não abrir rede nem CORS amplo. Browser somente integração same-origin em ambiente controlado; para produção exigir HTTPS, cookie HttpOnly/Secure/SameSite e CSRF; sem tokens em localStorage. Desktop mantém token em memória. Nenhum endpoint comercial desprotegido, inclusive empresas/filiais. Entregar CRUD protegido de grupo, empresa, filial, usuários, perfis e vínculos.
## 3.2 Catálogo
- Categorias por empresa, unidades de medida, produtos (código, descrição, categoria, unidade, ativo), disponibilidade por filial, imagens opcionais. Campos são baseline a refinar. Arquivos de imagem com IDs gerados, limites, validação de conteúdo, sem traversal, acesso autorizado; definir backup conjunto. Não implementar estoque, composição ou tributação.
## 3.3 Cardápios e preços
- Cardápios por filial e canal (salão/delivery inicialmente), itens referenciam produto, ordenação e disponibilidade. Preços por produto/filial/canal/vigência; almoço/jantar podem ser faixas de oferta configuráveis. Uma única regra de resolução documentada, sem preços concorrentes ambíguos; testar limites e sobreposição. Usar inteiros em centavos ou precisão fixa, nunca float. Não duplicar produto para mudar preço. Sem publicação externa ou vendas.
## 3.4 Ambientes e mesas
- Ambientes por filial; mesas com identificação única por ambiente, capacidade opcional, ativo e ordenação. Separar cadastro físico de atendimento; não persistir estados fictícios de ocupação. Sem comandas, reservas ou pedidos.
## UI transversal
- Preservar shell VCL/TFrame, cliente HTTP assíncrono, ThemeManager e temas nativos. Ícones SVG via TImageCollection/TVirtualImageList se disponíveis, licença documentada; tooltips no menu recolhido, agrupamento por módulo, ações consistentes, campos com validação, grids com seleção e altura legível, DPI 100/125/150%, foco e teclado. Quatro KPIs em linha quando houver espaço, sem comprometer leitura. Status de API discreto; demonstração claramente identificada. Nenhum SQL no cliente.
- React: separar laboratório das páginas operacionais; consultas autorizadas conforme contratos, navegação compacta, alvos de toque >=44px, mapa de mesas em grade responsiva e catálogo com imagens opcionais; sem simular persistência. Não replicar todo administrativo VCL na web. Estados loading/empty/error/offline; não armazenar credenciais.
## 3.5 Aceite e execução
- Implementar uma fatia vertical por vez (domínio, aplicação, repositório, migração, HTTP, VCL, testes); primeiro organização e segurança, depois catálogo, cardápio e mesas. Commits pequenos; parar diante de bloqueio real, documentar e pedir decisão, sem inventar aprovação.
- Testar isolamento cruzado, IDs adulterados, permissões, sessão expirada/revogada, bootstrap repetido, concorrência, integridade, rollback, precisão monetária, imagens inválidas, API offline e UI. Executar scripts Delphi/API/Desktop, Vitest, build e Playwright desktop/tablet/celular. Capturas reais claro/escuro e relatório por incremento; não afirmar testes não executados.
- Tratar alertas npm audit em tarefa separada, sem atualização major automática. Manter fora de escopo vendas, caixa, fiscal, cozinha, delivery operacional, sincronização, acesso remoto e publicação pública.

## Registro de execução

- **3.0, primeiro incremento:** tipos e migração de organização, modelo relacional
  de destino, contrato OpenAPI inicial, integridade e concorrência. Ver
  `phase-3.0-report.md` e ADR-0004. Nenhum CRUD comercial foi exposto.
- **Decisões de segurança:** sessões de 8h/30min, tentativas 5/15min com espera de
  15min e recuperação local assistida aprovadas explicitamente pelo responsável;
  registro em `security-proposal.md`.
- **Próxima fatia:** qualificação Argon2id e implementação 3.1 por incrementos.
  Catálogo, cardápios/preços, ambientes/mesas e homologação continuam pendentes.

Atualizações posteriores: a qualificação Argon2id foi concluída (ADR-0005 e
`phase-3.1-crypto-report.md`). Bootstrap local, sessões e página VCL Acesso foram
entregues no incremento `phase-3.1-auth-report.md`, com 67 testes Delphi e
integração HTTP/UI real. A aprovação posterior de CNPJ único gerou a migração 003.
CRUD organizacional e gestão RBAC/vínculos permanecem a próxima fatia; login
não significa autorização geral nem conclusão da Etapa 3.1 inteira.

Atualização 2026-11-29: fatias 3.1 (gestão RBAC/usuários), 3.2, 3.3, 3.4 e 3.5 entregues;
ver `phase-3-report.md`, ADR-0007, ADR-0008 e ADR-0009. Limitações e decisões pendentes
estão listadas no relatório.
