# Design System Desktop — Rhema (normativo)

## Regra central
Toda nova tela, inclusive modal, deve reproduzir a linguagem visual dos componentes Rhema existentes: cards/painéis com cantos suavizados, tipografia, espaçamentos, ícones, superfícies e estados de interação consistentes. Um formulário VCL com controles soltos não é uma entrega aceitável.

## Antes de editar
1. Leia as normas de arquitetura e Delphi moderno já existentes (Delphi 13 Florence).
2. Localize no código os componentes Rhema reais, o frame-base, ThemeManager e os DFM de uma tela de consulta e de um modal aprovado. Identifique classes, propriedades e composição efetivamente disponíveis.
3. Use essas referências como fonte de verdade. Não invente classes, propriedades, fontes, cores ou raios. Se não houver referência aprovada para modal, proponha uma composição usando os mesmos componentes do frame e solicite aprovação visual antes de replicar.

## Obrigatório
- Preservar a estrutura inicial do frame-base, inclusive quando hospedado em modal. Usar o mecanismo existente de herança/composição quando compatível.
- Usar cards Rhema para agrupar conteúdo, com superfícies, margens internas e cantos definidos pelo padrão existente.
- Reutilizar fontes, pesos, tamanhos, ícones, tokens e ThemeManager; não impor Segoe UI, cores RGB ou valores arbitrários se o projeto já define esses atributos.
- Usar TRhemDataGrid nas consultas administrativas, quando aplicável.
- DFM como fonte do layout; controllers conforme as normas MVC existentes. Não usar TAction/TActionList.
- Estados normal, hover, foco, desabilitado, erro, vazio e carregamento coerentes com o produto.

## Rejeição imediata
Controles espalhados diretamente sobre o Form, substituição de cards por painéis genéricos sem equivalência visual, bordas quadradas indevidas, fontes divergentes, cores fixas, criação programática do layout sem justificativa, duplicação de componentes ou alteração global do tema para corrigir uma tela.
