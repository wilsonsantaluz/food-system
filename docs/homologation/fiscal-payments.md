# Fiscal e pagamentos — estado e checklist

## Fronteiras

| Camada | Estado | Observação |
| --- | --- | --- |
| Registro interno de recebimentos | Implementado e testado | `order_payments`, caixa, troco, divisão e pagamento por item; sem transação bancária |
| Maquininha: simulador local | Implementado e testado | Sem validade financeira; bloqueado com NFC-e em produção |
| Maquininha: Smart TEF (API em nuvem) | Implementado, **não homologado** | Adaptador testado contra provedor falso; API real só chamada diretamente; falta homologação oficial |
| TEF dedicado (pinpad/SiTef) | Fora do escopo | |
| PIX dinâmico próprio | Planejado | PIX na maquininha depende do Smart TEF; QR de rastreamento não é QR de pagamento |
| Emissão fiscal ACBr/NFC-e | Implementada com SEFAZ simulada | XML, assinatura e validação reais; respostas SEFAZ vêm do simulador de teste |
| Homologação fiscal real | Aguardando homologação externa | Exige certificado A1 real, CSC e autorização SEFAZ |

## O que foi validado automaticamente

`scripts/test-nfce-api.py` (3/3) com certificado autoassinado e SEFAZ simulada:

- autorização (cStat 100) no pagamento e DANFE;
- rejeição, retransmissão, contingência offline e autorização posterior;
- duplicidade com consulta e adoção do protocolo;
- denegação, cancelamento, consulta e inutilização;
- permissões e emissão desligada.

Nenhum XML, protocolo ou resultado real de SEFAZ foi inventado. O teste usa banco descartável.

## Maquininha (Smart TEF e simulador)

Documentação do provedor: <http://docs.smarttef.com.br> (única fonte usada). Base `https://api.smarttef.mobi`,
cabeçalhos `Authorization: Bearer <token da loja>` e `ocp-apim-subscription-key`.

Fluxo: a intenção é gravada antes da chamada externa; o recebimento só entra, pelas regras normais,
depois da confirmação. O servidor acompanha por consulta (a cada 5 s, inclusive após reiniciar).
Sem resposta, a cobrança fica `unknown` e a comanda não aceita outra. Aprovação que não pôde ser
lançada (caixa fechado, saldo mudou) fica `approved` para lançamento manual auditado.

### Simulador local

1. Web, Administração > Financeiro > Maquininhas: habilitar, ambiente **Simulação**, cadastrar os
   terminais, associar as formas (crédito, débito, PIX, voucher) e salvar.
2. Abrir o link de cada maquininha virtual (`/maquininha/<chave>`) no celular da rede local, pelo
   endereço HTTPS do servidor (o certificado local precisa ser aceito no aparelho).
3. Receber uma comanda no Desktop ou no PDV web, escolher a forma integrada e cobrar.
4. No celular, aprovar, recusar, cancelar, ficar ocupada, não responder, aprovar com atraso,
   aprovar duas vezes ou responder ao estorno.

### Smart TEF oficial

1. Pedir credenciais e ambiente de homologação a `contato@smarttef.com.br`.
2. Na mesma tela, ambiente **homologação** ou **produção**, informar token da loja, token do gateway
   e o número de série (`serial_pos`) de cada maquininha. As credenciais ficam cifradas no servidor
   (DPAPI) e não voltam para as telas.

### Regras

- Estorno confirmado desfaz o recebimento: o pagamento vira `refunded`, o caixa ganha a saída na mesma
  forma, a comanda volta a receber e a NFC-e autorizada é cancelada. O estoque baixado não volta.
  Cobrada de novo, a comanda emite uma NFC-e nova; a cancelada fica no histórico.
  Se o caixa do recebimento já fechou, a saída vai para o caixa aberto de quem estorna.
- O caixa não fecha com cobrança ou estorno sem desfecho.
- "Permitir lançamento manual" (padrão: sim) é por filial; desligado, a forma integrada só é recebida
  pela maquininha.
- Garçom: sem regra própria; valem as permissões e o caixa do operador.

### Limites conhecidos

- O cancelamento da NFC-e segue o prazo da SEFAZ. Se for recusado, o estorno continua valendo e a
  cobrança mostra que falta cancelar a nota.
- Cobrança sem resposta do provedor mantém o caixa aberto até haver desfecho.
- Sem listagem automática de terminais e sem webhook (a documentação só prevê token fixo, sem
  assinatura). Modo QR offline fica para o futuro.
- Não há cabeçalho de idempotência no provedor: o sistema não repete operação financeira sozinho.

### Testes automatizados

- `scripts/test-card-payments-api.py` (7): aprovação, recusa, parcial, por item, idempotência,
  sem resposta e aprovação tardia, estorno com devolução no caixa, bloqueio do fechamento, lançamento manual, isolamento entre filiais,
  reinício do servidor e adaptador contra provedor falso.
- `scripts/test-card-payments-fiscal.py` (3): NFC-e com SEFAZ simulada, cancelamento no estorno, nota nova na nova cobrança, bloqueio em produção e dois
  operadores cobrando o mesmo saldo.

### Ensaio com a API real (2026-12-08)

Chamadas diretas à API, fora do sistema, com o aplicativo de homologação e adquirente simulada
(`br.com.smarttef.getnet.simulado`, sem movimento de dinheiro): cobrança de crédito criada (201,
`PDT`), exibida no portal, aprovada no aparelho e consultada como `CNC`, com NSU e autorização de
preenchimento (`NONE-NSU`, `NONE-AUTH`) e bandeira vazia. Token inválido responde 401 e cobrança
inexistente, 400. Cancelamento, estorno e o ciclo completo pelo sistema não foram exercitados.
Não é homologação.

### Para homologar

- [ ] Credenciais e terminal de homologação do Smart TEF.
- [ ] Criar, consultar, cancelar e estornar com o provedor real; conferir estados e campos.
- [ ] Conferir `tpIntegra`, CNPJ da adquirente, bandeira e autorização na NFC-e.
- [ ] Conferir o estorno completo (recebimento, caixa e nota) com o provedor real.

## Checklist para homologação real (assistida)

- [ ] Certificado digital A1 válido da empresa (arquivo PFX e senha sob custódia).
- [ ] CSC e ID do token da SEFAZ do estado.
- [ ] Configuração tributária (CFOP, CST/CSOSN, NCM, alíquotas) revisada por contador.
- [ ] Ambiente de homologação SEFAZ selecionado; série/número reservados.
- [ ] Autorização de uma NFC-e de teste e conferência do XML/protocolo.
- [ ] Rejeição provocada e correção (ex.: NCM inválido) sem perder a venda.
- [ ] Contingência offline e transmissão posterior.
- [ ] Cancelamento dentro do prazo e justificativa.
- [ ] Inutilização de faixa, se aplicável.
- [ ] Impressão do DANFE (Fortes/ACBr) e conferência do QR fiscal.
- [ ] Retorno ao ambiente normal e bloqueio de emissão em produção durante testes.
- [ ] Guarda dos XMLs/protocolos e política de retenção.
- [ ] Nenhuma credencial fiscal em log, tela, captura ou repositório.

## Pagamentos

- [ ] Formas internas: dinheiro, débito, crédito, PIX manual e fiado conforme cadastro.
- [ ] Divisão igual e por item, com arredondamento e saldo.
- [ ] Pagamento duplicado pela mesma chave idempotente.
- [ ] Caixa aberto/fechado e vínculo do recebimento à sessão.
- [ ] Maquininha em produção somente após contrato, credenciais e homologação do provedor.

## Riscos e dependências

- Certificado/CSC reais não estão disponíveis neste ambiente.
- A SEFAZ pode mudar regras/URLs; validar com o contador e o provedor.
- Smart TEF exige contrato, credenciais e testes com valores reais autorizados.
- Não executar transações financeiras reais sem autorização expressa do responsável.
