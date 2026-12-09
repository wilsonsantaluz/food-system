import { Add, Close, Remove } from "@mui/icons-material";
import { Alert, Box, Button, Checkbox, CircularProgress, Dialog, DialogActions, DialogContent, DialogTitle,
  FormControlLabel, IconButton, Radio, Stack, TextField, Typography, useMediaQuery } from "@mui/material";
import { useTheme } from "@mui/material/styles";
import { useQuery } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import type { MenuItem } from "../../../shared/api/client";
import { formatCents } from "../../../shared/api/client";
import type { OrdersApi } from "../../../features/orders/api";
import { allowsRepeat, checkGroup, maxNoteLength, maxQuantity, priceLine, selectionsValid, stepOption,
  toggleOption } from "../../../features/cart/cart";
import type { Selection } from "../../../features/cart/cart";
import type { TabletOptionGroup } from "../../../features/menu/api";

function rule(group: TabletOptionGroup): string {
  if (group.min_answers === 0 && group.min_quantity > 0) return group.max_answers === 1 ? "Escolha 1" : `Escolha de 1 a ${group.max_answers}`;
  if (group.min_answers === 0) return group.max_answers === 1 ? "Opcional" : `Opcional, até ${group.max_answers}`;
  if (group.min_answers === group.max_answers) return `Escolha ${group.min_answers}`;
  return `Escolha de ${group.min_answers} a ${group.max_answers}`;
}

export function ProductOptionsDialog({ item, api, token, establishmentId, onClose, onConfirm }: {
  item: MenuItem; api: OrdersApi; token: string; establishmentId: string;
  onClose: () => void;
  onConfirm: (choice: { quantity: number; note: string; selections: Selection[]; sizeId?: string }) => void;
}) {
  const theme = useTheme();
  const fullScreen = useMediaQuery(theme.breakpoints.down("sm"));
  const options = useQuery({
    queryKey: ["staff-options", establishmentId, item.product_id],
    queryFn: () => api.options(token, establishmentId, item.product_id),
  });
  const groups = useMemo(() => (options.data ?? []) as unknown as TabletOptionGroup[], [options.data]);
  const [selections, setSelections] = useState<Selection[]>([]);
  const [quantity, setQuantity] = useState(1);
  const [note, setNote] = useState("");
  const [sizeId, setSizeId] = useState("");
  const sizes = item.has_sizes ? item.sizes ?? [] : [];
  const size = sizes.find(entry => entry.id === sizeId) ?? null;
  const ready = options.isSuccess;
  const valid = ready && (sizes.length === 0 || size !== null) && selectionsValid(groups, selections);
  const price = ready ? priceLine(size ? size.amount_cents : item.amount_cents ?? 0, groups, selections, quantity) : null;

  function changeOption(group: TabletOptionGroup, optionId: string, checked: boolean) {
    if (checked) setSelections(current => toggleOption(group, current, optionId));
    else setSelections(current => current.filter(selection => selection.optionId !== optionId));
  }

  return <Dialog open onClose={onClose} fullWidth maxWidth="sm" fullScreen={fullScreen}
    aria-labelledby="pdv-product-title">
    <DialogTitle id="pdv-product-title" sx={{ pr: 6 }}>
      {item.description}
      <IconButton aria-label="Fechar" onClick={onClose} sx={{ position: "absolute", right: 8, top: 8 }}>
        <Close />
      </IconButton>
      {item.composition && <Typography variant="body2" color="text.secondary" sx={{ fontWeight: 400 }}>
        {item.composition}</Typography>}
      <Typography color="primary" sx={{ fontWeight: 800, fontSize: 22, mt: 1 }}>
        {size ? `${size.name} · ${formatCents(size.amount_cents)}`
          : `${sizes.length > 1 ? "A partir de " : ""}${formatCents(item.amount_cents)}`}
      </Typography>
    </DialogTitle>
    <DialogContent dividers>
      {options.isPending && <Stack alignItems="center" sx={{ py: 4 }}><CircularProgress size={28} /></Stack>}
      {options.isError && <Alert severity="error" action={<Button onClick={() => void options.refetch()}>Tentar de novo</Button>}>
        Não foi possível carregar os complementos deste produto.
      </Alert>}
      {ready && <Stack spacing={3}>
        {sizes.length > 0 && <Box component="fieldset" sx={{ border: 0, p: 0, m: 0 }}>
          <Typography component="legend" sx={{ fontWeight: 700, fontSize: 18 }}>Tamanho</Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mb: 1 }}>Escolha 1</Typography>
          <Stack spacing={0.5}>
            {sizes.map(entry => <FormControlLabel key={entry.id} control={<Radio checked={sizeId === entry.id}
              onChange={() => setSizeId(entry.id)} />} label={`${entry.name} · ${formatCents(entry.amount_cents)}`} />)}
          </Stack>
        </Box>}
        {groups.map(group => {
          return <Box key={group.id} component="fieldset" sx={{ border: 0, p: 0, m: 0 }}>
            <Typography component="legend" sx={{ fontWeight: 700, fontSize: 18 }}>{group.question}</Typography>
            <Typography variant="body2" color="text.secondary" sx={{ mb: 1 }}>{rule(group)}</Typography>
            <Stack spacing={0.5}>
              {group.options.map(option => {
                const choice = selections.find(selection => selection.optionId === option.id);
                const single = group.max_answers === 1;
                return <Box key={option.id}>
                  <FormControlLabel control={single
                    ? <Radio checked={choice !== undefined} onChange={event => changeOption(group, option.id, event.target.checked)} />
                    : <Checkbox checked={choice !== undefined} onChange={event => changeOption(group, option.id, event.target.checked)} />}
                  label={`${option.description}${option.additional_cents > 0 ? ` · + ${formatCents(option.additional_cents)}` : ""
                    }${option.included ? " · incluso" : ""}`} />
                  {choice && allowsRepeat(group) && group.max_quantity > 1 && <Stack direction="row"
                    alignItems="center" spacing={1} sx={{ ml: 5, mb: 1 }}>
                    <IconButton size="small" aria-label={`Diminuir ${option.description}`}
                      onClick={() => setSelections(current => stepOption(group, current, option.id, -1))}><Remove /></IconButton>
                    <Typography aria-live="polite">{choice.quantity}</Typography>
                    <IconButton size="small" aria-label={`Aumentar ${option.description}`}
                      onClick={() => setSelections(current => stepOption(group, current, option.id, 1))}><Add /></IconButton>
                  </Stack>}
                </Box>;
              })}
            </Stack>
            {!checkGroup(group, selections).ok && <Typography variant="body2" color="warning.main" sx={{ mt: 1 }}>
              {checkGroup(group, selections).message}
            </Typography>}
          </Box>;
        })}
        <Box>
          <Typography sx={{ fontWeight: 700, fontSize: 18, mb: 1 }}>Quantidade</Typography>
          <Stack direction="row" alignItems="center" spacing={1}>
            <IconButton aria-label="Diminuir quantidade" onClick={() => setQuantity(value => Math.max(1, value - 1))}>
              <Remove /></IconButton>
            <Typography sx={{ minWidth: 40, textAlign: "center", fontWeight: 700, fontSize: 20 }} aria-live="polite">
              {quantity}</Typography>
            <IconButton aria-label="Aumentar quantidade"
              onClick={() => setQuantity(value => Math.min(maxQuantity, value + 1))}><Add /></IconButton>
          </Stack>
        </Box>
        <TextField label="Observação (opcional)" value={note} multiline minRows={2}
          inputProps={{ maxLength: maxNoteLength }} onChange={event => setNote(event.target.value)} fullWidth />
      </Stack>}
    </DialogContent>
    <DialogActions sx={{ p: 2, gap: 1, flexWrap: "wrap" }}>
      {price && <Box sx={{ flex: 1, minWidth: 160 }}>
        <Typography variant="body2" color="text.secondary">
          {price.addonsCents > 0 ? `Adicionais ${formatCents(price.addonsCents)}` : "Sem adicionais"}
        </Typography>
        <Typography sx={{ fontWeight: 800, fontSize: 22 }}>
          {price.priced ? `Total ${formatCents(price.totalCents)}` : "Total calculado pelo servidor"}
        </Typography>
      </Box>}
      <Button variant="contained" size="large" disabled={!valid}
        onClick={() => onConfirm({ quantity, note: note.trim(), selections, ...(size ? { sizeId: size.id } : {}) })} sx={{ minHeight: 48 }}>
        Adicionar à comanda
      </Button>
    </DialogActions>
  </Dialog>;
}
