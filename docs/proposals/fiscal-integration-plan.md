# Plano: incorporação da emissão fiscal (nfeserver → RhemAlice-Food)

- **Status:** PLANO — decisões F1–F8 **aprovadas como recomendadas** (2026-11-30); F8: o
  responsável providencia certificado A1 e CSC de homologação.
- **Data:** 2026-11-30
- **Origem:** decisão do responsável de não usar o NFEServer separado (substitui D10) e de
  trazer emissão, cancelamento e demais serviços para a API, **sem** manifestação do
  destinatário. Código analisado: `C:\Work\nfeserver`.

## 1. O que o nfeserver faz hoje

| Parte | Conteúdo |
|---|---|
| Serviços | `validar` (assina e transmite NF-e), `cancelar`, `inutilizar`, `cartaCorrecao` (CC-e) |
| Entrada | o cliente envia a **nota pronta** em JSON; `databinding.nfe_v400` (14,6 mil linhas, gerado do XSD) converte para XML; o servidor só assina, transmite e guarda o retorno |
| Empresa (`TEmpresa`) | CNPJ, razão social, endereço (logradouro, número, complemento, bairro, cidade, código IBGE, UF), telefone, IE, IM, certificado A1 (PFX em base64 + nome do arquivo + senha), validade, ambiente (1 produção / 2 homologação), contingência |
| Persistência | DAOs próprios para empresa, NF-e, cancelamento, inutilização, CC-e e log |
| HTTP | servidor e handlers próprios em `/dfeapi/...`, mais um painel web (jQuery/Bootstrap) |
| Bibliotecas | ACBr **0.9.0a** (unidades `pcn*`, anteriores à reescrita atual do ACBr), OpenSSL 1.0 (`libeay32`/`ssleay32`, sem suporte desde 2019), libxmlsec, FortesReport (DANFE), SuperObject |

## 2. Diferenças que mudam o plano

1. **O nfeserver só emite NF-e modelo 55** (`ModeloDF := moNFe`). Não tem NFC-e: não usa
   CSC/IdCSC, QR Code nem DANFE de bobina. A NFC-e (modelo 65), que é o documento do
   restaurante, precisa ser **implementada**, não apenas copiada.
2. **O nfeserver não monta a nota.** Ele recebe o documento pronto de um PDV. No
   RhemAlice-Food a nota nasce da **comanda quitada**: itens, quantidades, preços,
   desconto, taxa de serviço e pagamentos. Isso exige dados fiscais que ainda não existem:
   - no **produto**: NCM, CFOP, origem, CST ou CSOSN, CEST quando houver, PIS/COFINS;
   - no **estabelecimento**: regime tributário (CRT), IE, endereço com código IBGE,
     certificado, CSC/IdCSC, série e próximo número da NFC-e, ambiente.
3. **As bibliotecas estão obsoletas.** ACBr 0.9.0a e OpenSSL 1.0 não devem ser trazidos.
   Proposta: **ACBr atual** (LGPL, gratuito, repositório oficial em revisão fixada, mesmo
   padrão de lock do Trysil/Horse), com criptografia nativa do Windows (WinCrypt +
   WinHTTP + MSXML). Assim não são necessárias as DLLs de OpenSSL/libxmlsec no Windows.
4. **O certificado A1 e a senha ficam em texto no banco do nfeserver.** Proposta: guardar
   o PFX e a senha **cifrados** com DPAPI da máquina (o serviço roda como LocalSystem).
   A API nunca devolve o certificado nem a senha, só titular, CNPJ e validade.
5. **O que não vem:** servidor HTTP próprio, painel web, DAOs, SuperObject e `databinding`.
   São substituídos por Horse, React, Trysil/Firebird, `System.JSON` e o modelo de nota do
   ACBr.

## 3. Arquitetura proposta

```
Domain/Entities        FiscalDocument (NFC-e/NF-e: número, série, chave, status, XML),
                       FiscalEvent (cancelamento, inutilização, CC-e), FiscalSettings do
                       estabelecimento, dados fiscais no Product
Application/Interfaces IFiscalProvider  (emitir, consultar, cancelar, inutilizar, CC-e,
                       status do serviço, gerar DANFE/QR Code), ICertificateVault
Application/Services   FiscalService: monta a nota a partir da comanda, numera, chama o
                       provider fora da transação, grava resultado, retenta pendentes
Infrastructure/Fiscal  AcbrFiscalProvider (ACBrNFe; modelo 65 e 55), DpapiCertificateVault
Api/Controllers        FiscalController: /v1/establishments/{id}/fiscal/...
```

- Emissão **fora da transação** da comanda (ADR-0013). O número é reservado numa
  transação curta; o envio à SEFAZ acontece depois; o resultado é gravado em outra.
- **Pendentes e contingência:** a nota não autorizada por falha de comunicação fica
  `pending` e um agendador interno retenta. A **NFC-e em contingência offline**
  (`tpEmis = 9`) permite vender sem internet (RNF-06), com transmissão posterior no prazo
  legal.
- Rotas previstas (estabelecimento no caminho, permissões `fiscal.*`):
  - `GET|PUT /fiscal/settings` (parâmetros; certificado enviado por upload, nunca devolvido)
  - `GET /fiscal/documents`, `GET /fiscal/documents/{id}` (+ `/xml`, `/danfe`)
  - `POST /fiscal/documents/{id}/cancel` (justificativa ≥ 15 caracteres)
  - `POST /fiscal/invalidations` (inutilização de faixa)
  - `POST /fiscal/documents/{id}/correction` (CC-e, só NF-e 55)
  - `GET /fiscal/status` (status do serviço SEFAZ da UF)
- `Establishment` ganha os campos do `TEmpresa`. CNPJ, IE e endereço são **por filial**
  (cada filial tem CNPJ e inscrição próprios). Razão social e nome fantasia ficam na filial.

## 4. Etapas

1. Dependência ACBr fixada e compilando no Delphi 13 Win32; vault de certificado (DPAPI).
2. Parâmetros fiscais do estabelecimento e dados fiscais do produto (migração, entidades,
   API, Desktop/React).
3. Provider ACBr: status do serviço, NFC-e autorizada em **homologação** com um certificado
   de teste do cliente, cancelamento e inutilização.
4. Emissão automática ao quitar a comanda, depende do módulo de comandas/pagamentos.
5. Contingência offline, retentativas, DANFE NFC-e (bobina ESC/POS) e QR Code.
6. NF-e modelo 55 e CC-e, se confirmado na seção 5.

Testes automatizados usam um provider falso. A homologação real exige certificado A1 e CSC
de homologação; sem eles, as etapas 3 a 5 não podem ser validadas de ponta a ponta.

## 5. Decisões (aprovadas como recomendadas em 2026-11-30)

Observação do responsável: a NFC-e é exigida pela legislação dos clientes que faturam acima do
limite do MEI (cerca de R$ 81 mil/ano); os clientes pequenos em geral não emitem. Por isso a
emissão é **opcional por estabelecimento** e, quando ativada, o **CSC é obrigatório**. Os
campos fiscais do produto devem prever **IBS/CBS** (reforma tributária) desde o início.

| # | Pergunta | Recomendação |
|---|---|---|
| F1 | Usar o **ACBr atual** (LGPL) em vez do 0.9.0a do nfeserver? | Sim |
| F2 | Certificado e senha **cifrados com DPAPI** da máquina? | Sim |
| F3 | Além da NFC-e, manter **NF-e modelo 55** (venda com CNPJ do destinatário) e CC-e na v1? | Não na v1; NFC-e primeiro |
| F4 | Manter a rota do nfeserver que recebe a **nota pronta em JSON**, para outros sistemas? | Não; a nota nasce da comanda |
| F5 | Onde imprimir o DANFE NFC-e: impressora do **caixa** (Desktop, ESC/POS) ou impressora ligada ao **servidor**? | Caixa (Desktop), com o servidor devolvendo os dados da impressão |
| F6 | **Contingência offline** da NFC-e na v1? | Sim (vender sem internet) |
| F7 | Quem preenche NCM/CFOP/CST/CSOSN dos produtos (contador ou importação de planilha)? | Cadastro manual + importação posterior |
| F8 | Há certificado A1 e CSC de **homologação** para validar? | Necessário para a etapa 3 |
