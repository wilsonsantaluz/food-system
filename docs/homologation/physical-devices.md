# Checklist de homologação física

Nenhum item abaixo foi executado nesta sessão. Marque data, aparelho, versão do sistema e
resultado. Use dados de teste; não fotografar credenciais, PIN, CPF ou dados de clientes.

## Android

- [ ] Chrome Android atualizado no mesmo Wi-Fi do servidor.
- [ ] HTTPS válido (CA interna instalada) e sem aviso de certificado.
- [ ] Instalação da PWA pelo menu “Instalar aplicativo”.
- [ ] Pareamento com código de uso único.
- [ ] Início do atendimento com PIN e código impresso da mesa.
- [ ] Orientação horizontal e vertical sem sobreposição; navegação inferior visível.
- [ ] Suspender o aparelho por 5 min e retomar: sessão e atendimento continuam.
- [ ] Perder e recuperar o Wi-Fi: aviso de desconexão e reconexão sem duplicar pedido.
- [ ] Atualização da aplicação (nova versão): versão exibida muda e atendimento não é perdido.
- [ ] Reinstalar a PWA: pareamento anterior não é reutilizado.
- [ ] Encerrar a conta e abrir novo atendimento: carrinho/conta da pessoa anterior não aparecem.
- [ ] Modo quiosque/screen pinning: botões de sistema ocultos e retorno exige sair do modo.
- [ ] Leitura de QR do comprovante e abertura do rastreamento no mesmo aparelho.

## iOS/iPadOS

- [ ] Safari atualizado acessando o HTTPS do servidor.
- [ ] Confiança do certificado (CA interna) verificada.
- [ ] “Adicionar à Tela de Início” e abertura em modo standalone.
- [ ] Pareamento e início do atendimento.
- [ ] Persistência da sessão após suspender o app e bloquear a tela.
- [ ] Rotação e áreas seguras (notch/home indicator).
- [ ] Atualização da PWA e recarga sem cache antigo.
- [ ] Limitações de instalação/notificações do iOS registradas.

## Impressora térmica

- [ ] Comanda de produção por setor em impressora Windows (RAW) e de rede:9100.
- [ ] Acentuação portuguesa (CP850) correta.
- [ ] Corte parcial de papel.
- [ ] Largura de 58 mm (32/42 colunas) e 80 mm (48 colunas).
- [ ] Comprovante não fiscal com “COMPROVANTE NAO FISCAL”.
- [ ] QR Code ESC/POS legível por celular Android e iPhone.
- [ ] Reimpressão marcada “*** REIMPRESSÃO ***” e token ainda válido.
- [ ] Falha/desligamento da impressora: trabalho fica `failed`, reimpressão funciona.
- [ ] Nenhum QR fiscal confundido com o QR de rastreamento.

## Televisor / painel público

- [ ] Navegador disponível no TV (Chrome/Firefox/WebView) na rede local.
- [ ] HTTP explícito (`RHEMALICE_FOOD_PANEL_ALLOW_HTTP=true`) ou HTTPS com CA confiável.
- [ ] Pareamento com código do Desktop e cookie persistente após reinício do TV.
- [ ] Tela cheia sem barras, legibilidade a 3–5 m, códigos grandes.
- [ ] Atualização automática, destaque de pronto e som opt-in.
- [ ] Reconexão após queda de rede/servidor sem intervenção.
- [ ] Revogação no Desktop derruba o painel na próxima leitura.
- [ ] Reinício do TV mantém o pareamento até a validade absoluta da credencial.

## Registro

| Item | Aparelho/modelo | Sistema | Data | Resultado | Observações |
| --- | --- | --- | --- | --- | --- |
| | | | | | |
