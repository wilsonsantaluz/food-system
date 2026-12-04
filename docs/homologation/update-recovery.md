# Atualização e recuperação — procedimento seguro

## Antes de atualizar

1. Confirme a versão de origem e a candidata (`version.txt`/notas).
2. Pare o serviço e garanta que nenhum `RhemAliceFood.Server.exe` esteja em execução.
3. Copie **o diretório de dados inteiro** (banco, `secrets`, imagens, configuração e logs) para
   outro disco/local:
   ```powershell
   Copy-Item -Recurse -LiteralPath 'C:\ProgramData\RhemAliceFood' `
     -Destination 'D:\backup\rhemalice-food-<data>'
   ```
4. Registre o hash do backup e teste a abertura de uma **cópia** do banco; não abra o banco de
   produção com ferramentas de escrita.
5. Exporte/guarde a configuração (`RhemAliceFood.Server.ini`) e os certificados.

## Atualização

1. Rode o instalador/atualizador da versão candidata; ele substitui binários e web, preserva
   banco/configuração/imagens e mantém serviço, certificados, firewall e URL ACL.
2. O servidor aplica migrações incrementais antes de abrir as portas. Não edite migrações
   publicadas.
3. Verifique `/health`, o serviço, o Desktop e o acesso de outra máquina.
4. Confira dados essenciais: empresa, usuários/perfis, terminais pareados, comandas em andamento,
   produtos/imagens, pagamentos e documentos fiscais.

## Recuperação

- **Falha do executável, migração concluída:** reinstale a versão anterior apenas com autorização.
  O schema novo permanece; não há rollback automático de schema.
- **Falha antes/durante a migração:** pare o serviço, preserve logs e o banco atual, e restaure o
  backup **somente** após decisão explícita. Restaurar um banco antigo sobre dados novos pode
  perder vendas.
- **Falha de dados/configuração:** restaure o diretório copiado em uma máquina/instalação de teste,
  valide e só depois substitua a produção.
- **Credenciais de terminal:** se o banco for restaurado em outra máquina, tokens de comprovante
  protegidos por DPAPI não podem ser decifrados; emita novos comprovantes. Terminais pareados
  continuam válidos (hash da credencial), respeitando a validade absoluta do painel.
- **Rollback de versão ≠ rollback de schema.** Documente a versão do schema
  (`schema_migrations`) antes e depois.

## Ensaio executado

`scripts/test-migration-upgrade.py` cria banco populado 023, copia um backup antes da atualização,
reaplica 024–028, reinicia duas vezes e confirma empresa, produto, comanda, pagamento, usuário,
perfil e terminal. O instalador também foi exercitado em atualização com serviço em execução,
preservando banco, configuração e imagens (`build/evidence/operational-web/phase-h/installer-powershell51.log`).
O ensaio não incluiu documento fiscal real porque não há certificado/CSC/SEFAZ neste ambiente; a
028 não altera tabelas fiscais, mas a preservação de XML/protocolos reais ainda depende da
homologação fiscal assistida.

## Não fazer

- Não restaurar backup antigo automaticamente sobre o banco atual.
- Não apagar `secrets` (HMAC de PIN, chaves DPAPI) sem plano de redefinição.
- Não reutilizar banco de cliente para testes destrutivos.
- Não publicar release sem checklist físico/fiscal concluído.
