# ADR-0025: Distribuição de releases na VPS Oracle

- **Status:** aceito pelo responsável em 2026-12-05; migração operacional nesta data.
- **Relaciona-se:** ADR-0018 (servidor do restaurante permanece independente).

## Contexto

Os instaladores e pacotes eram servidos por nginx em 192.168.1.61 e túnel SSH
reverso na porta 19095 até o Caddy Oracle. O responsável solicitou eliminar essa
dependência local caso a VPS comportasse a distribuição.

Inspeção: Oracle Linux, um núcleo com duas threads visíveis, 945 MiB de RAM,
aproximadamente 448 MiB disponíveis, 23 GiB livres no volume raiz e CPU ociosa.
O Caddy existente consome aproximadamente 38 MiB, limitado a 96 MiB. Há swap
em uso; a avaliação autoriza hospedagem estática, sem migrar o ia-portal.

## Decisão

- Servir `/rhemalice-food/` diretamente pelo Caddy existente, com volume somente
  leitura de `/srv/rhemalice-food/releases`. Sem novo processo de servidor.
- Preservar URL HTTPS, assinaturas, hashes, suporte a Range,
  cache revalidado dos manifestos e alias do Setup, e cache imutável dos versionados.
- Publicação por SSH/SCP para `oracle-ubuntu`, usuário `opc`. A assinatura permanece
  na estação de desenvolvimento; chaves privadas não são copiadas à VPS.
- Preservar nginx, arquivos e túnel locais para retorno; os túneis do ia-portal
  e suas rotas permanecem ativos.

## Retorno e operação

O container anterior, parado, é preservado com nome
`ia-portal-web-before-food-<UTC>`; o nome exato está em
`/home/opc/food-migration-backup-container`. Para retorno, parar e renomear o
container atual, devolver o nome `ia-portal-web` ao anterior e iniciá-lo usando
`sudo /usr/local/bin/docker -H unix:///run/ia-portal-docker.sock`.
O túnel 19095 precisa estar ativo; após novas publicações na VPS, sincronizar os
arquivos de volta antes do retorno. Não manter dois containers usando 80/443.

Por orientação explícita do responsável, manter somente a última release na VPS.
As versões antigas copiadas inicialmente e os arquivos intermediários da migração
foram removidos. A versão 0.9.31 contém pacote e Setup totalizando 39.219.828 bytes
(39,22 MB), além dos pequenos arquivos de manifesto, assinatura e índice.
O alias `RhemAliceFood.Setup.exe` usa hard link ao Setup versionado, sem duplicar
espaço. O `latest.json` e sua assinatura são preservados byte a byte; Setups anteriores
consultam a mesma URL da versão atual. O acervo local não foi alterado.

Monitorar espaço e RAM a cada publicação. Crescimento futuro exige retenção
definida pelo responsável ou mais disco.
Esta decisão não altera o servidor Windows, banco, API nem clientes instalados.
