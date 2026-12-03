# Release 0.9.19 — correção dos modais de terminais, pareamento e clientes

## Causa raiz

Os formulários `TTerminalEditForm`, `TPairingForm` e `TCustomersForm` criavam `TApiRunner` apenas
na intenção, mas **não tinham construtor**. O campo `FRunner` permanecia `nil`; o `OnClick` de
Salvar desabilitava o botão e acessava `FRunner.Run`, gerando Access Violation capturada pelo
`Application.OnException`. Nenhuma requisição HTTP era iniciada. O mesmo defeito afetava o
pareamento e o cadastro de clientes.

## Correção

- Construtor explícito nos três modais criando `TApiRunner.Create(Self)`.
- Salvar do terminal protegido contra falha de inicialização da chamada, reabilitando o botão e
  exibindo a mensagem (sem descartar exceções).
- Revisão estática: nenhum outro formulário do Desktop usa `FRunner` sem construtor.
- Ajustes anteriores preservados: seleção da linha no menu de contexto, ativar/inativar sem
  editor fixo, null-safety do diagnóstico/QR, ícones do menu, remoção do autoatendimento sem
  garçom e encoding UTF-8 dos textos.

## Exclusão de terminal na instalação existente

A instalação desta máquina estava na **0.9.15** (`version.txt`), anterior às rotas de exclusão da
fase 9.9. O Desktop novo enviava `DELETE /v1/establishments/{e}/table-terminals/{id}`, mas o
servidor antigo respondia `404 not_found` — daí a mensagem “Terminal não encontrado. Atualize a
lista”. Não é falha do cadastro nem do banco: o servidor precisa ser atualizado. A 0.9.19 inclui
o servidor com a rota, a transação de exclusão e as migrações; o Setup atualiza os binários
preservando banco, configuração e certificados.

## Validação

- Compilação Delphi completa: OK.
- `test-terminals-api.py`, `test-tablet-session-api.py` e `test-customers-api.py`: OK.
- A validação visual/funcional dos modais será feita manualmente pelo responsável no Desktop
  compilado; nenhuma automação de mouse/teclado é executada nesta entrega.
