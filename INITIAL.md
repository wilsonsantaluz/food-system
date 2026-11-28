# Restaurant Management System — Project Bootstrap

Atue como arquiteto de software sênior e desenvolvedor especialista em Embarcadero Delphi, FireDAC, SQLite, APIs REST, React e arquitetura de sistemas comerciais.

## Objetivo

Criar a estrutura inicial de um sistema de gestão para uma rede de churrascarias, utilizando como referência funcional sistemas de food service como o Consumer, sem copiar código proprietário, identidade visual ou recursos protegidos.

O sistema deverá suportar múltiplas empresas e estabelecimentos, permitindo inicialmente a operação independente de cada unidade.

## Stack tecnológica

- Embarcadero Delphi 12 Athens, sujeito à confirmação da versão instalada.
- VCL para aplicação administrativa Windows.
- Horse para API REST.
- FireDAC para persistência.
- SQLite como banco de dados inicial.
- React, TypeScript e Vite para interfaces web.
- PWA para tablets e celulares.
- DUnitX para testes Delphi.
- Vitest para testes frontend.
- ACBr para futuras integrações fiscais e impressão.

## Arquitetura

Adotar um monólito modular com separação explícita entre:

- Domain
- Application
- Infrastructure
- API Server
- Desktop
- Web Clients
- Automated Tests

A API deverá ser executável independentemente da aplicação desktop, com possibilidade de instalação como Windows Service.

Nenhuma interface cliente deverá acessar diretamente o banco de dados. Todo acesso deverá ocorrer por meio dos serviços da aplicação.

## Requisitos arquiteturais

1. Aplicar SOLID e separação de responsabilidades.
2. Utilizar interfaces para abstração de repositórios.
3. Não implementar regras de negócio em formulários VCL.
4. Não utilizar componentes de acesso ao banco diretamente nos formulários.
5. Utilizar injeção de dependência explícita.
6. Implementar migrações versionadas do banco.
7. Utilizar queries parametrizadas.
8. Implementar transações para operações financeiras.
9. Utilizar valores monetários com precisão fixa, evitando ponto flutuante binário.
10. Preparar o modelo para múltiplas filiais.
11. Implementar autenticação e autorização por permissões.
12. Preparar auditoria de operações críticas.
13. Utilizar identificadores globalmente únicos para entidades que futuramente serão sincronizadas.
14. Implementar proteção contra duplicidade de pedidos por idempotência.
15. Não introduzir dependências comerciais sem aprovação.
16. Manter o funcionamento operacional local sem dependência de serviços na internet.

## Módulos previstos

- Empresas e filiais.
- Usuários e permissões.
- Produtos, categorias e cardápios.
- Mesas e comandas.
- Rodízio e buffet.
- Pedidos de salão.
- Pedidos de balcão.
- Produção de cozinha e bar.
- Caixa e PDV.
- Financeiro.
- Clientes.
- Delivery.
- Reservas e agendamentos.
- Relatórios.
- Documentos fiscais.
- Cardápio digital público.
- Integração WhatsApp.
- Sincronização entre estabelecimentos.

## Primeira etapa

Não implementar todos os módulos imediatamente.

Inicialmente:

1. Inspecionar o ambiente de desenvolvimento e identificar a versão do Delphi e as dependências disponíveis.
2. Criar a estrutura de diretórios do monorepositório.
3. Criar o AGENTS.md com regras obrigatórias para agentes de desenvolvimento.
4. Criar README.md.
5. Documentar a arquitetura e as decisões técnicas.
6. Criar o levantamento inicial de requisitos funcionais e não funcionais.
7. Elaborar o modelo inicial de entidades e relacionamentos.
8. Definir a estratégia de migrações do SQLite.
9. Definir os contratos iniciais da API REST.
10. Elaborar um roadmap incremental de implementação.
11. Criar a fundação mínima dos projetos Delphi e frontend.
12. Criar testes iniciais e scripts de compilação.

## Documentação obrigatória

- docs/requirements.md
- docs/architecture.md
- docs/business-rules.md
- docs/database-model.md
- docs/api-contracts.md
- docs/design-system.md
- docs/roadmap.md
- docs/adr/

Registrar decisões arquiteturais relevantes em Architecture Decision Records.

## Critérios de qualidade

Não inventar regras comerciais ainda não especificadas. Registrar dúvidas e hipóteses para validação.

Não declarar uma funcionalidade concluída sem verificar sua compilação e executar os testes disponíveis.

Caso o compilador Delphi não esteja disponível, informar explicitamente a limitação.

Ao finalizar a primeira etapa, apresentar os arquivos criados, decisões arquiteturais, dependências, riscos técnicos e próximos passos.