# ADR-0008: cadastros declarativos com escopo por rota e RBAC por vínculo

- **Status:** aceito para as fatias 3.1 a 3.4
- **Data:** 2026-11-29
- **Origem:** autorização da Etapa 3 (`phase-3-implementation.md`) e aprovações de catálogo/preço.

## Contexto

Nove cadastros (categorias, unidades, produtos, disponibilidade, cardápios, itens,
preços, ambientes, mesas) repetem o mesmo ciclo: listar com filtro e paginação,
consultar, criar, alterar com versão, inativar, auditar e isolar por empresa/filial.
Escrever cada um à mão (como o módulo de organização) multiplicaria código e risco.

## Decisão

- **Domínio** (`RhemAliceFood.Domain.Resources`): cada cadastro é um `TResourceRule`
  com campos tipados (texto, código, inteiro, dinheiro em centavos, booleano,
  referência, instante UTC, escolha), limites, obrigatoriedade, filtros e permissão.
  Validação pura, sem banco nem HTTP. Regras cruzadas (vigência `fim > início`) ficam ali.
- **Aplicação** (`TRecordService`): autenticar → transação → resolver escopo pela rota
  no banco → autorizar → validar → conferir referências ativas → gravar → auditar.
- **Infraestrutura** (`TRecordRepository`): SQL montado apenas com nomes constantes do
  domínio; valores sempre parametrizados; toda consulta filtra `company_id` e, quando
  aplicável, `establishment_id`. ID de outro escopo responde 404 (não revela existência).
- **Escopo vem da rota**: `/v1/companies/{id}/...` e `/v1/establishments/{id}/...`.
  O corpo nunca define empresa/filial. A empresa de uma filial é lida do banco.
- **Autorização** (`TScopedAuthorizer`): vínculo de instalação vale para tudo; de empresa,
  para a empresa e suas filiais ativas; de filial, para a filial e — só leitura — para
  o catálogo compartilhado da empresa. Perfis inativos, empresas/filiais inativas não
  concedem acesso. Negações são auditadas. Permissões atômicas (`catalog.read`, ...)
  têm escopo mínimo: permissão de instalação só em perfil de instalação; de empresa,
  nunca em perfil de filial. O perfil do administrador inicial é protegido e o último
  vínculo dele não pode ser removido.
- **Integridade no banco**: FKs compostas por empresa/filial impedem referência cruzada
  mesmo com defeito na aplicação; código de produto/unidade e identificação de mesa
  únicos sem diferenciar maiúsculas; gatilho impede vigências ativas sobrepostas.
- **Imagens**: PNG/JPEG validados pelo conteúdo (assinatura e dimensões), até 512 KiB e
  4096 px, 5 por produto, arquivo nomeado só pelo ID gerado no servidor
  (`<dados>\images\<id>.bin`), gravado antes do registro e removido em caso de falha.
  Backup: copiar banco e pasta `images` juntos.
- **Disponibilidade**: sem registro, o produto está disponível na filial; um registro
  ativo com `available = false` o retira do cardápio daquela filial. Decisão técnica
  reversível, pendente de validação comercial.

## Consequências

Um cadastro novo é uma entrada no catálogo de regras mais uma migração. Regras muito
específicas continuam possíveis por ganchos de validação. Listagens retornam no máximo
100 itens por página; a tela VCL informa quando há mais. Busca textual usa `instr`
literal (sem curingas). Não há exclusão física de cadastros (inativação).

## Revisões

- **2026-11-29 — ADR-0011:** produtos (com imagens), preços, cardápios e itens de
  cardápio passam, na Fase 5, a agregados explícitos. O motor declarativo permanece
  temporariamente para categorias, unidades, disponibilidade, ambientes e mesas.
  Contratos, escopo pela rota, regras de imagem e de disponibilidade inalterados.
- **2026-11-29 — target-architecture.md § 5:** a semântica de `TScopedAuthorizer`
  foi formalizada como política única. A troca de implementação só ocorre depois do
  teste diferencial de equivalência, e a verificação adicional permissão × vínculo
  depende da decisão DA-1.
