# Distribuição de releases na Oracle — 2026-12-05

Migração da distribuição ativa, conforme ADR-0025. Não altera a aplicação nem o banco.

## Resultado

- URL preservada: `https://santaluz.ddns.net/rhemalice-food/`.
- Versão ativa preservada: **0.9.31**, manifesto e assinatura originais.
- Somente a última release, conforme orientação do responsável: seis nomes de
  arquivo (pacote, Setup versionado, alias, manifesto, assinatura e índice),
  ocupando aproximadamente 38 MiB em disco. Pacote e Setup somam 39,22 MB.
  O alias usa hard link ao Setup versionado e não duplica espaço.
- Todos os arquivos publicados conferidos com SHA-256 obtido da origem local.
- Releases anteriores e cópias intermediárias removidas da VPS. Acervo local
  preservado em 192.168.1.61. A atualização para a versão
  atual continua disponível para Setups antigos pela mesma URL de `latest.json`.

## Evidências

O próprio Setup oficial foi baixado por HTTPS e executado com `--verify-only`
em pasta isolada, sem instalar nem alterar serviço/banco. Saída:

```text
version=0.9.31
Baixado e conferido (SHA-256): rhemalice-food-0.9.31.zip
Baixado e conferido (SHA-256): RhemAliceFood.Setup-0.9.31.exe
result=ok
```

Verificações adicionais: Caddy `validate` aprovado; manifesto HTTP 200 e
`no-cache`; pacote HTTP 200 e cache imutável; alias com Range retornando 206
e tamanho correto; POST 405; arquivo inexistente 404; `/rhemalice-food/health`
retornando `ok`; `/health/ready` do ia-portal retornando `{"status":"ready"}`;
login HTTP 200. A rota Food usa `file_server` e volume somente leitura, sem
proxy à porta 19095. Publicação SSH sem senha com acesso de escrita conferido.
Parser PowerShell e `git diff --check` aprovados. Sem build/regressão da aplicação,
pois a mudança é de hospedagem e destino de publicação.

Após a troca: 492 MiB de RAM disponíveis, 22 GiB livres no volume raiz, Caddy
com aproximadamente 13 MiB logo após reiniciar e limite preservado de 96 MiB.
Essas medições validam a operação estática observada, sem constituir teste de
carga ou capacidade para hospedar o ia-portal.

## Retorno

Container anterior preservado, parado:
`ia-portal-web-before-food-20261205T175157Z`. Configuração anterior e certificados
preservados; nginx e túnel locais mantidos. Procedimento no ADR-0025.
Chave SSH temporária de transferência revogada e removida na origem;
servidores HTTP temporários de transferência encerrados.
