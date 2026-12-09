import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import ButtonBase from "@mui/material/ButtonBase";
import Chip from "@mui/material/Chip";
import CircularProgress from "@mui/material/CircularProgress";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import IconButton from "@mui/material/IconButton";
import Stack from "@mui/material/Stack";
import TextField from "@mui/material/TextField";
import Typography from "@mui/material/Typography";
import useMediaQuery from "@mui/material/useMediaQuery";
import { useTheme } from "@mui/material/styles";
import AddIcon from "@mui/icons-material/Add";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import CloseIcon from "@mui/icons-material/Close";
import RadioButtonUncheckedIcon from "@mui/icons-material/RadioButtonUnchecked";
import RemoveIcon from "@mui/icons-material/Remove";
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import {
  allowsRepeat, buildLine, checkGroup, maxNoteLength, maxQuantity, newKey, priceLine, selectionsValid, stepOption,
  toggleOption,
} from "../../features/cart/cart";
import type { CartLine, Selection } from "../../features/cart/cart";
import { buildSteps, canSkip, nextLabel, stepComplete, stepCounter } from "../../features/cart/steps";
import { canOrder, hasSizes, optionRule, optionsQueryKey, priceCaption } from "../../features/menu/api";
import type { TabletMenuApi, TabletMenuItem, TabletOptionGroup, TabletSize } from "../../features/menu/api";
import { formatCents } from "../../shared/api/client";
import { ProductPhoto } from "./ProductPhoto";

/**
 * Montagem do produto em etapas (Fase 9.4 + etapas): tamanho (se houver), uma pergunta por tela com o
 * contador "2 de 6", voltar, pular as opcionais e, por último, quantidade e observação. Foto,
 * descrição, composição e o total ficam fixos. "Adicionar" só no fim, com o produto pedível, as
 * escolhas válidas e a mesa com comanda aberta (blocked vazio). Em edição (initial), abre na
 * revisão e salva a linha do carrinho.
 */
export function ProductDialog({ item, menuApi, initial, blocked, onClose, onConfirm }: {
  item: TabletMenuItem; menuApi: TabletMenuApi; initial?: CartLine; blocked: string;
  onClose: () => void; onConfirm: (line: CartLine) => void;
}) {
  const theme = useTheme();
  const compact = useMediaQuery(theme.breakpoints.down("sm"));
  const orderable = canOrder(item);
  const options = useQuery({
    queryKey: optionsQueryKey(item.product_id),
    queryFn: ({ signal }) => menuApi.options(item.product_id, signal),
    enabled: orderable,
  });
  const [selections, setSelections] = useState<Selection[]>(initial?.selections ?? []);
  const [quantity, setQuantity] = useState(initial?.quantity ?? 1);
  const [note, setNote] = useState(initial?.note ?? "");
  const [size, setSize] = useState<TabletSize | null>(
    initial?.sizeId ? (item.sizes ?? []).find(s => s.id === initial.sizeId) ?? null : null);
  const [stepIndex, setStepIndex] = useState<number | null>(initial ? -1 : 0);
  const groups = options.data ?? [];
  const ready = orderable && options.isSuccess;
  const steps = buildSteps(item, groups);
  // Em edição o primeiro passo é a revisão (última etapa); sem edição, a primeira etapa.
  const index = stepIndex === null || stepIndex < 0 ? (initial ? steps.length - 1 : 0) : Math.min(stepIndex, steps.length - 1);
  const step = steps[index];
  const baseCents = size ? size.amount_cents : item.amount_cents ?? 0;
  const price = priceLine(baseCents, groups, selections, quantity);
  const sizeOk = !hasSizes(item) || size !== null;
  const valid = ready && sizeOk && selectionsValid(groups, selections) && price.priced;
  const canConfirm = valid && blocked === "";
  const confirm = () => {
    if (!canConfirm) return;
    onConfirm(buildLine({ item, groups, selections, quantity, note, size }, initial?.lineId ?? newKey()));
  };
  const last = index === steps.length - 1;
  const caption = priceCaption(item);

  return <Dialog open onClose={onClose} fullWidth maxWidth="sm" fullScreen={compact} aria-labelledby="produto-titulo"
    scroll="paper">
    <Box sx={{ position: "relative" }}>
      <ProductPhoto url={item.image_url} height={compact ? 160 : 200} />
      <IconButton aria-label="Fechar" onClick={onClose} sx={{ position: "absolute", top: 8, right: 8,
        bgcolor: "background.paper", "&:hover": { bgcolor: "background.paper" }, boxShadow: 2 }}>
        <CloseIcon />
      </IconButton>
    </Box>
    <DialogTitle id="produto-titulo" sx={{ fontSize: 24, pb: 0 }}>{item.description}</DialogTitle>
    <Box sx={{ px: 3, pt: 0.5 }}>
      {item.composition && <Typography color="text.secondary" sx={{ fontSize: 16 }}>{item.composition}</Typography>}
      {orderable
        ? <Typography color="primary" sx={{ fontWeight: 700, fontSize: 20, mt: 0.5 }}>
          {size ? `${size.name} · ${formatCents(size.amount_cents)}`
            : `${caption ? `${caption} ` : ""}${formatCents(item.amount_cents)}`}</Typography>
        : <Alert severity="info" sx={{ mt: 1 }}>Produto indisponível no momento.</Alert>}
    </Box>
    <DialogContent dividers sx={{ mt: 1 }}>
      {orderable && options.isPending && <CircularProgress size={28} aria-label="Carregando opções" />}
      {orderable && options.isError && <Alert severity="warning">Não foi possível carregar as opções deste produto.</Alert>}
      {ready && <>
        <Typography role="status" color="text.secondary" sx={{ fontSize: 14, mb: 1 }}>
          Etapa {stepCounter(index, steps.length)}</Typography>
        {step.kind === "size" && <SizePicker sizes={step.sizes} value={size} onChange={setSize} />}
        {step.kind === "group" && <OptionGroupPicker group={step.group} selections={selections}
          onSelections={setSelections} />}
        {step.kind === "finish" && <FinishStep quantity={quantity} onQuantity={setQuantity} note={note} onNote={setNote}
          summary={reviewText(size, groups, selections)} />}
        {last && blocked !== "" && <Alert severity="warning" sx={{ mt: 2 }}>{blocked}</Alert>}
      </>}
    </DialogContent>
    {ready && <DialogActions sx={{ p: 2, gap: 1, flexWrap: "wrap" }}>
      <PriceSummary unitCents={price.unitCents} addonsCents={price.addonsCents} totalCents={price.totalCents}
        quantity={quantity} />
      <Button size="large" disabled={index === 0} onClick={() => setStepIndex(index - 1)} sx={{ minHeight: 56 }}>
        Voltar
      </Button>
      {last
        ? <Button size="large" variant="contained" disabled={!canConfirm} onClick={confirm} sx={{ minHeight: 56, px: 3 }}>
          {initial ? "Salvar alterações" : "Adicionar ao pedido"}
        </Button>
        : <Button size="large" variant="contained" disabled={!stepComplete(step, selections, size) && !canSkip(step)}
          onClick={() => setStepIndex(index + 1)} sx={{ minHeight: 56, px: 3 }}>
          {nextLabel(steps, index, selections)}
        </Button>}
    </DialogActions>}
  </Dialog>;
}

/** Resumo do que foi escolhido, mostrado na última etapa. */
function reviewText(size: TabletSize | null, groups: TabletOptionGroup[], selections: Selection[]): string {
  const parts = groups.flatMap(group => group.options.flatMap(option => {
    const selection = selections.find(s => s.optionId === option.id);
    return selection ? [`${selection.quantity > 1 ? `${selection.quantity}× ` : ""}${option.description}`] : [];
  }));
  return [size ? size.name : "", ...parts].filter(Boolean).join(" · ");
}

function SizePicker({ sizes, value, onChange }: {
  sizes: TabletSize[]; value: TabletSize | null; onChange: (size: TabletSize) => void;
}) {
  return <Box component="fieldset" aria-labelledby="tamanho-titulo" sx={{ border: 0, m: 0, p: 0, minWidth: 0 }}>
    <Typography id="tamanho-titulo" component="h3" sx={{ fontWeight: 600, fontSize: 18, mb: 1 }}>
      Escolha o tamanho</Typography>
    <Stack spacing={1}>
      {sizes.map(size => {
        const selected = value?.id === size.id;
        return <ButtonBase key={size.id} role="radio" aria-checked={selected} onClick={() => onChange(size)}
          sx={{ justifyContent: "flex-start", gap: 1.5, minHeight: 56, px: 2, borderRadius: 2, border: 2,
            borderColor: selected ? "primary.main" : "divider", bgcolor: selected ? "action.selected" : "background.paper",
            textAlign: "left" }}>
          {selected ? <CheckCircleIcon color="primary" /> : <RadioButtonUncheckedIcon color="disabled" />}
          <Typography sx={{ flex: 1, fontSize: 17 }}>{size.name}</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 16, whiteSpace: "nowrap" }}>
            {formatCents(size.amount_cents)}</Typography>
        </ButtonBase>;
      })}
    </Stack>
  </Box>;
}

function FinishStep({ quantity, onQuantity, note, onNote, summary }: {
  quantity: number; onQuantity: (quantity: number) => void; note: string; onNote: (note: string) => void; summary: string;
}) {
  return <Stack spacing={3}>
    {summary && <Typography sx={{ fontSize: 16 }}>{summary}</Typography>}
    <Box>
      <Typography component="h3" sx={{ fontWeight: 600, fontSize: 18, mb: 1 }} id="quantidade-titulo">Quantidade</Typography>
      <Stepper value={quantity} min={1} max={maxQuantity} onChange={onQuantity} label="Quantidade"
        labelledBy="quantidade-titulo" />
    </Box>
    <TextField label="Observação (opcional)" placeholder="Ex.: sem cebola, bem passado" value={note} multiline
      minRows={2} onChange={event => onNote(event.target.value.slice(0, maxNoteLength))}
      helperText={`${note.length}/${maxNoteLength}`} slotProps={{ htmlInput: { maxLength: maxNoteLength } }} />
  </Stack>;
}

function PriceSummary({ unitCents, addonsCents, totalCents, quantity }: {
  unitCents: number; addonsCents: number; totalCents: number; quantity: number;
}) {
  return <Box sx={{ flex: 1, minWidth: 180 }} aria-live="polite">
    {addonsCents > 0 && <Typography color="text.secondary" sx={{ fontSize: 15 }}>
      {formatCents(unitCents)} + adicionais {formatCents(addonsCents)}{quantity > 1 ? ` (× ${quantity})` : ""}
    </Typography>}
    {addonsCents === 0 && quantity > 1 && <Typography color="text.secondary" sx={{ fontSize: 15 }}>
      {formatCents(unitCents)} × {quantity}
    </Typography>}
    <Typography sx={{ fontWeight: 700, fontSize: 22 }}>Total {formatCents(totalCents)}</Typography>
  </Box>;
}

/** Escolhas, quantidade e observação (sem busca de dados; usado também nos testes). */
export function ProductCustomizer({ groups, selections, onSelections, quantity, onQuantity, note, onNote }: {
  groups: TabletOptionGroup[]; selections: Selection[]; onSelections: (selections: Selection[]) => void;
  quantity: number; onQuantity: (quantity: number) => void; note: string; onNote: (note: string) => void;
}) {
  return <Stack spacing={3}>
    {groups.map(group => <OptionGroupPicker key={group.id} group={group} selections={selections}
      onSelections={onSelections} />)}
    <Box>
      <Typography component="h3" sx={{ fontWeight: 600, fontSize: 18, mb: 1 }} id="quantidade-titulo">Quantidade</Typography>
      <Stepper value={quantity} min={1} max={maxQuantity} onChange={onQuantity} label="Quantidade"
        labelledBy="quantidade-titulo" />
    </Box>
    <TextField label="Observação (opcional)" placeholder="Ex.: sem cebola, bem passado" value={note} multiline
      minRows={2} onChange={event => onNote(event.target.value.slice(0, maxNoteLength))}
      helperText={`${note.length}/${maxNoteLength}`} slotProps={{ htmlInput: { maxLength: maxNoteLength } }} />
  </Stack>;
}

function OptionGroupPicker({ group, selections, onSelections }: {
  group: TabletOptionGroup; selections: Selection[]; onSelections: (selections: Selection[]) => void;
}) {
  const check = checkGroup(group, selections);
  const repeat = allowsRepeat(group);
  const full = check.answers >= group.max_answers || check.quantity >= group.max_quantity;
  const titleId = `pergunta-${group.id}`;
  return <Box component="fieldset" aria-labelledby={titleId} sx={{ border: 0, m: 0, p: 0, minWidth: 0 }}>
    <Box sx={{ display: "flex", alignItems: "center", gap: 1, mb: 1, flexWrap: "wrap" }}>
      <Typography id={titleId} component="h3" sx={{ fontWeight: 600, fontSize: 18 }}>{group.question}</Typography>
      <Chip size="small" label={optionRule(group)} color={check.ok ? "default" : "warning"}
        variant={check.ok ? "outlined" : "filled"} />
    </Box>
    {!check.ok && check.message && <Typography role="status" color="warning.main" sx={{ fontSize: 15, mb: 1 }}>
      {check.message}</Typography>}
    <Stack spacing={1}>
      {group.options.map(option => {
        const selected = selections.find(s => s.optionId === option.id);
        const unavailable = group.pricing === "average" && (option.amount_cents === null || option.amount_cents === undefined);
        const disabled = unavailable || (!selected && full && group.max_answers !== 1);
        const extra = group.pricing === "average"
          ? (unavailable ? "indisponível" : formatCents(option.amount_cents as number))
          : option.included || option.additional_cents === 0 ? "" : `+ ${formatCents(option.additional_cents)}`;
        return <Box key={option.id} sx={{ display: "flex", alignItems: "center", gap: 1 }}>
          <ButtonBase role={group.max_answers === 1 ? "radio" : "checkbox"} aria-checked={Boolean(selected)}
            disabled={disabled} onClick={() => onSelections(toggleOption(group, selections, option.id))}
            sx={{ flex: 1, justifyContent: "flex-start", gap: 1.5, minHeight: 56, px: 2, borderRadius: 2,
              border: 2, borderColor: selected ? "primary.main" : "divider",
              bgcolor: selected ? "action.selected" : "background.paper", opacity: disabled ? 0.5 : 1,
              textAlign: "left" }}>
            {selected ? <CheckCircleIcon color="primary" /> : <RadioButtonUncheckedIcon color="disabled" />}
            <Typography sx={{ flex: 1, fontSize: 17 }}>{option.description}</Typography>
            {extra && <Typography color="text.secondary" sx={{ fontSize: 16, whiteSpace: "nowrap" }}>{extra}</Typography>}
          </ButtonBase>
          {repeat && selected && <Stepper value={selected.quantity} min={0} max={group.max_quantity}
            label={`Quantidade de ${option.description}`}
            onChange={value => onSelections(stepOption(group, selections, option.id, value > selected.quantity ? 1 : -1))} />}
        </Box>;
      })}
    </Stack>
  </Box>;
}

/** Mais/menos com alvos de toque de 48 px. */
export function Stepper({ value, min, max, onChange, label, labelledBy }: {
  value: number; min: number; max: number; onChange: (value: number) => void; label: string; labelledBy?: string;
}) {
  return <Box role="group" aria-label={labelledBy ? undefined : label} aria-labelledby={labelledBy}
    sx={{ display: "inline-flex", alignItems: "center", border: 1, borderColor: "divider", borderRadius: 6 }}>
    <IconButton aria-label={`Diminuir ${label.toLowerCase()}`} disabled={value <= min} onClick={() => onChange(value - 1)}
      sx={{ width: 48, height: 48 }}><RemoveIcon /></IconButton>
    <Typography aria-live="polite" sx={{ minWidth: 36, textAlign: "center", fontWeight: 700, fontSize: 20 }}>{value}</Typography>
    <IconButton aria-label={`Aumentar ${label.toLowerCase()}`} disabled={value >= max} onClick={() => onChange(value + 1)}
      sx={{ width: 48, height: 48 }}><AddIcon /></IconButton>
  </Box>;
}
