# Release 0.9.21 — pacote de instalação sem fontes

## Correção

A 0.9.20 levou para o pacote arquivos `.dfm` do Desktop e o `.drc` da galeria de
componentes, que são fontes/artefatos de compilação e não são usados em execução. O
`publish-release.ps1` agora exclui fontes e artefatos de build do ZIP (`*.pas`, `*.dfm`,
`*.dpr`, `*.dproj`, `*.dpk`, `*.inc`, `*.drc`, `*.dcp`, `*.dcpil`, `*.local`).

O teste de publicação passou a verificar que o pacote não contém esses arquivos.

## Conteúdo

- Mesmas correções funcionais e visuais da 0.9.20.
- Instalação/atualização passa a copiar apenas executáveis, web, Firebird, fiscal, estilos,
  licenças e scripts necessários.
