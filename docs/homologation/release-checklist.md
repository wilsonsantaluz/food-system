# Checklist da release candidata 0.9.28

## Gerada e verificada

- [x] Versão `0.9.28` em `VERSION` e no Desktop.
- [x] Build Delphi completo e build React de produção.
- [x] Pacote sem `.ini`, `.fdb`, logs, fontes ou credenciais.
- [x] Manifesto `latest.json` assinado (ECDSA P-256) e `SHA256SUMS.txt`.
- [x] Zip/Setup com SHA-256 conferido.
- [x] Instalador PowerShell 5.1: instalação, admin inicial, serviço, HTTPS, atualização e
      desinstalação.
- [x] Testes automatizados do gate da fase.
- [x] Notas, limitações, instalação, atualização/recuperação e operação rápida.
- [x] Evidências comerciais sem dados pessoais/credenciais.

## Pendente antes de publicar

- [ ] Homologação em Android/iOS/quiosque.
- [ ] Impressora térmica e QR em papel.
- [ ] TV física e rede local real.
- [ ] Reinício do Windows e acesso por outra máquina no ambiente instalado.
- [ ] Instalador no PowerShell 7.
- [ ] SEFAZ real/certificado/CSC e meios de pagamento integrados.
- [ ] Repetir o gate após qualquer correção.

## Decisão

Não publicar automaticamente. A candidata serve para homologação assistida; a publicação exige
aprovação do responsável e os itens acima concluídos.
