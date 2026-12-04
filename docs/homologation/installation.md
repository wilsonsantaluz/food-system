# Manual de instalação (Windows)

## Requisitos

- Windows 10/11 x64 com PowerShell 5.1; PowerShell 7 recomendado para validação, não obrigatório.
- Porta HTTP (padrão 8090) e HTTPS (padrão 8443) livres; acesso administrativo para serviço,
  firewall, certificado e URL ACL.
- Firebird Embedded e libsodium acompanham o pacote.
- Servidor na rede local; clientes no mesmo Wi-Fi/LAN para tablets e TVs.

## Instalação

1. Execute `RhemAliceFood.Setup-0.9.28.exe` como administrador **ou**:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1 `
     -PackageDir <pasta-do-pacote>
   ```
2. O instalador cria diretórios, serviço `RhemAlice-Food Server` (delayed-auto), URL ACL,
   certificado/CA, firewall e publica o React. Ele **não** define usuário/senha padrão.
3. Crie o administrador inicial (uma vez):
   ```powershell
   & '<instalação>\RhemAliceFood.AdminTool.exe' bootstrap
   ```
   Informe login e senha fortes; guarde-os. Não existe credencial padrão.
4. Verifique:
   ```powershell
   Invoke-RestMethod http://127.0.0.1:8090/health
   Get-Service 'RhemAlice-Food Server'
   ```
5. Abra o Desktop, entre e cadastre empresa/filial. Em **Salão e mesas › Terminais**, cadastre o
   tablet/TV e gere o código de pareamento.
6. Para TV em HTTP na LAN, configure explicitamente
   `RHEMALICE_FOOD_PANEL_ALLOW_HTTP=true` no serviço; prefira HTTPS e instale a CA no aparelho.

## Verificação rápida

- [ ] `/health` responde 200 em HTTP e HTTPS.
- [ ] Serviço reinicia sozinho após `Restart-Service`.
- [ ] Firewall libera as portas para a LAN.
- [ ] Desktop acessa pelo endereço de rede (outra máquina).
- [ ] AdminTool bootstrap não cria conta padrão; login inválido é recusado.
- [ ] Backup do diretório de dados configurado.

## Limitações desta rodada

A instalação/serviço foi validada em PowerShell 5.1. PowerShell 7, reinício real do Windows e
cliente de outra máquina permanecem como validação assistida (ver
[README.md](README.md)).
