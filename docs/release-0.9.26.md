# Release 0.9.26 — código da mesa igual ao cadastro

## Mudança de fluxo

- O código informado no tablet passou a ser o **identificador da mesa** já cadastrado em
  Salão e mesas › Mesas. Não existe mais geração aleatória nem hash de código de acesso.
- O identificador é definido uma vez no cadastro e permanece estável; editar a identificação
  altera o código usado pelo garçom.
- A PWA não formata mais o código como `ABC-DEF`: aceita a identificação (até 20 caracteres).
- O Desktop exibe o código no editor da mesa a partir da identificação, sem botão de geração.
- A rota `POST /tables/{id}/access-code` permanece por compatibilidade, mas apenas devolve a
  identificação atual; não grava nem invalida nada.
- O início do atendimento localiza a mesa por `UPPER(TRIM(identification))` na filial; se houver
  identificações duplicadas, o código é ambíguo e o atendimento é recusado até o cadastro ser
  corrigido. O PIN individual continua sendo a credencial secreta.

## Validação

- `test-tablet-session-api.py`: 9/9.
- Vitest: 77/77; build web concluído.
- DUnitX: 125/125 e 48/48.
