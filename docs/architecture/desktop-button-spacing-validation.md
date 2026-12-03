# Espaçamento das ações do Desktop — 2026-12-03

## Retorno do responsável após recompilar

O responsável informou que o resultado visual continua aparentando o mesmo
problema. A medição abaixo comprova a distância geométrica, mas não representa
aprovação visual. O aumento de 8 para 12 pixels lógicos foi pequeno e manteve
Cancelar com `Kind = bkGhost`, sem contorno permanente. A revisão da separação
visual permanece pendente de aceite; não atribuir o retorno a build antigo sem
evidência. O novo requisito funcional de habilitação dos botões está registrado
como RF-10 em `docs/requirements.md` e detalhado no ciclo de vida dos CRUDs.

## Ajuste e evidência anteriores

A implementação posterior do contorno e do estado funcional está documentada em
[desktop-editor-actions-validation.md](desktop-editor-actions-validation.md).

Os 23 botões Cancelar dos editores e diálogos foram ajustados de 8 para 12 pixels
lógicos de margem em direção à ação principal. A alteração está nos DFM e mantém
o alinhamento e a escala do VCL, sem compensações de posição em Pascal.

Referências consultadas: biblioteca `docs/ui-mockups`, mock de mesas e
`design-tokens.css`, cujo agrupamento de ações usa intervalo de 12 pixels.

## Validação visual real

Servidor, banco e perfil Desktop temporários, independentes da instalação do
cliente. Login pela API, cadastro de ambiente e mesa M06, abertura da edição pelo
grid e alternância de tema com o editor aberto.

- Temas Glow (escuro) e Windows (claro), escala de 125% / 120 DPI.
- Distância medida entre os limites dos botões: 15 pixels físicos em ambos.
- Limites superior e inferior coincidentes, sem interseção horizontal.
- Cancelar fecha a edição. Nenhum banco ou configuração do cliente foi utilizado.
- Capturas locais: `build/evidence/button-spacing/table-dark.png` e
  `build/evidence/button-spacing/table-light.png`; medições em `results.json`.

O combo de ambiente continua com a aparência nativa de cada VCL Style, diferente
do mock HTML. Isso já existia e não foi alterado por este ajuste. As demais telas
foram auditadas nos DFM; a conferência visual real foi realizada na tela de mesas.
Não foi feita abertura dos formulários no designer da IDE nem validação visual
adicional em outros monitores/DPI.

## Compilação e testes

- `scripts\test-delphi.cmd`: compilação Delphi 13 Florence, 125 testes do núcleo
  e 40 testes Desktop aprovados, sem falhas ou erros.
- `npm test -- --run`: 77 testes aprovados.
- `npm run build`: concluído.
- Build isolado: `build/button-spacing/`; logs em `build/button-spacing-*.log`.
