# ADR-0001: monolito modular para a fundacao inicial

- **Status:** Aceito
- **Data:** 2026-11-28

## Contexto

O produto precisa atender varias unidades e combinar interfaces Delphi e web
com operacao local. Os requisitos disponiveis nao justificam distribuir a
primeira versao entre servicos com implantacao e dependencias de rede
independentes.

## Decisao

Organizar o produto como monolito modular: uma API Delphi executavel por
separado dos clientes, com fronteiras explicitas entre dominio, aplicacao,
infraestrutura, API, interfaces e testes. Usar SQLite/FireDAC como direcao
inicial para persistencia, sem introduzir acesso ao banco nos clientes.

## Consequencias

- Uma implantacao local consegue atender os clientes sem um servico de nuvem.
- Fronteiras entre modulos, interfaces de repositorio e injecao explicita devem
  ser preservadas dentro do mesmo processo.
- A API pode ser iniciada sem um cliente desktop.
- Tecnologias comerciais ou dependencias de terceiros permanecem sujeitas a
  avaliacao; a dependencia Horse requer validacao antes de aprovacao.
- Eventual distribuicao futura exigira revisao documentada deste ADR.

## Alternativas consideradas

- Microsservicos nao foram justificados pelos requisitos iniciais e aumentariam
  dependencias de rede para uma operacao que precisa poder funcionar localmente.
- Acesso direto ao banco por interfaces reduziria isolamento e impediria
  concentrar seguranca, migracoes e regras nos servicos da aplicacao.
