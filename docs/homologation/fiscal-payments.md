# Fiscal e pagamentos — estado e checklist

## Fronteiras

| Camada | Estado | Observação |
| --- | --- | --- |
| Registro interno de recebimentos | Implementado e testado | `order_payments`, caixa, troco, divisão e pagamento por item; sem transação bancária |
| Integração bancária / adquirente | Fora do escopo | Nenhum provedor integrado nesta fase |
| TEF | Planejado | Não implementado; não declarar homologado |
| PIX dinâmico | Planejado | Não implementado; QR de rastreamento não é QR de pagamento |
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
- [ ] TEF/PIX somente após contrato, credenciais e homologação do provedor.

## Riscos e dependências

- Certificado/CSC reais não estão disponíveis neste ambiente.
- A SEFAZ pode mudar regras/URLs; validar com o contador e o provedor.
- TEF/PIX exigem decisão de provedor, pinpad e testes com valores reais autorizados.
- Não executar transações financeiras reais sem autorização expressa do responsável.
