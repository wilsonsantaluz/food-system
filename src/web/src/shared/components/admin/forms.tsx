import { useEffect, useId, useRef, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import {
  Alert, Box, Button, Dialog, DialogActions, DialogContent, DialogTitle, FormControlLabel,
  InputAdornment, Stack, Switch, TextField, Typography,
} from "@mui/material";
import CloudUploadOutlined from "@mui/icons-material/CloudUploadOutlined";
import { alpha } from "@mui/material/styles";
import { BusyOverlay } from "./primitives";
import { formatCentsInput, formatMilli, parseCents, parseMilli } from "./format";

type EntityModalProps = {
  open: boolean;
  title: string;
  description?: ReactNode;
  onClose: () => void;
  onSubmit: () => void;
  submitLabel?: string;
  busy?: boolean;
  error?: string;
  children: ReactNode;
  maxWidth?: "xs" | "sm" | "md" | "lg";
};

/** Modal de cadastro: sempre sobre a consulta; nunca um formulário lateral permanente. */
export function EntityModal({
  open, title, description, onClose, onSubmit, submitLabel = "Salvar", busy, error,
  children, maxWidth = "sm",
}: EntityModalProps) {
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!busy) onSubmit();
  }
  return <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth={maxWidth}
    component="div">
    <Box component="form" onSubmit={submit} noValidate>
      <DialogTitle sx={{ fontFamily: theme => theme.typography.h1.fontFamily, fontWeight: 400,
        fontSize: 26, pb: description ? 0.5 : 1.5 }}>
        {title}
        {description && <Typography component="div" sx={{ fontFamily: theme => theme.typography.fontFamily,
          fontSize: 14.5, color: "text.secondary", mt: 0.75, lineHeight: 1.55 }}>
          {description}
        </Typography>}
      </DialogTitle>
      <DialogContent>
        {error && <Alert severity="error" role="alert" sx={{ mb: 2 }}>{error}</Alert>}
        <Stack spacing={2} sx={{ pt: 1 }}>{children}</Stack>
      </DialogContent>
      <DialogActions sx={{ px: 3, pb: 2.5, pt: 1, gap: 1 }}>
        {busy && <Box sx={{ flex: 1 }}><BusyOverlay /></Box>}
        <Button onClick={onClose} disabled={busy} color="inherit">Cancelar</Button>
        <Button type="submit" variant="contained" disabled={busy}>{submitLabel}</Button>
      </DialogActions>
    </Box>
  </Dialog>;
}

type ConfirmDialogProps = {
  open: boolean;
  title: string;
  message: ReactNode;
  confirmLabel?: string;
  busy?: boolean;
  error?: string;
  tone?: "danger" | "primary";
  /** Conteúdo opcional (ex.: justificativa obrigatória) abaixo da mensagem. */
  children?: ReactNode;
  onConfirm: () => void;
  onClose: () => void;
};

export function ConfirmDialog({
  open, title, message, confirmLabel = "Confirmar", busy, error, tone = "danger",
  children, onConfirm, onClose,
}: ConfirmDialogProps) {
  return <Dialog open={open} onClose={busy ? undefined : onClose} fullWidth maxWidth="xs">
    <DialogTitle sx={{ fontFamily: theme => theme.typography.h1.fontFamily, fontWeight: 400,
      fontSize: 24 }}>{title}</DialogTitle>
    <DialogContent>
      {error && <Alert severity="error" role="alert" sx={{ mb: 2 }}>{error}</Alert>}
      <Box sx={{ color: "text.secondary", fontSize: 15, lineHeight: 1.6 }}>{message}</Box>
      {children && <Box sx={{ mt: 2 }}>{children}</Box>}
    </DialogContent>
    <DialogActions sx={{ px: 3, pb: 2.5, gap: 1 }}>
      <Button onClick={onClose} disabled={busy} color="inherit">Cancelar</Button>
      <Button onClick={onConfirm} disabled={busy} variant="contained"
        color={tone === "danger" ? "error" : "primary"}>{confirmLabel}</Button>
    </DialogActions>
  </Dialog>;
}

type FormFieldProps = {
  label: string;
  value: string;
  onChange: (value: string) => void;
  required?: boolean;
  type?: "text" | "email" | "password" | "date" | "datetime-local" | "number";
  error?: string;
  helperText?: string;
  maxLength?: number;
  autoFocus?: boolean;
  disabled?: boolean;
  multiline?: boolean;
  placeholder?: string;
  startAdornment?: string;
};

export function FormField({
  label, value, onChange, required, type = "text", error, helperText, maxLength,
  autoFocus, disabled, multiline, placeholder, startAdornment,
}: FormFieldProps) {
  return <TextField label={label} value={value} onChange={event => onChange(event.target.value)}
    required={required} type={type} placeholder={placeholder} autoFocus={autoFocus}
    disabled={disabled} multiline={multiline} minRows={multiline ? 2 : undefined}
    fullWidth error={Boolean(error)} helperText={error ?? helperText}
    inputProps={{ maxLength }} InputProps={startAdornment
      ? { startAdornment: <InputAdornment position="start">{startAdornment}</InputAdornment> }
      : undefined} />;
}

type SelectFieldProps = {
  label: string;
  value: string;
  onChange: (value: string) => void;
  options: Array<{ value: string; label: string }>;
  required?: boolean;
  error?: string;
  helperText?: string;
  disabled?: boolean;
  emptyLabel?: string;
};

export function SelectField({
  label, value, onChange, options, required, error, helperText, disabled, emptyLabel = "—",
}: SelectFieldProps) {
  const id = useId();
  return <Box>
    <Typography component="label" htmlFor={id} sx={{ display: "block", fontSize: 13,
      color: "text.secondary", mb: 0.5 }}>{label}{required ? " *" : ""}</Typography>
    <Box component="select" id={id} value={value} disabled={disabled}
      onChange={event => onChange(event.target.value)}
      aria-invalid={error ? true : undefined}
      sx={theme => ({
        width: "100%", height: 56, px: 1.75, fontSize: 15, color: "text.primary",
        border: `1px solid ${error ? theme.palette.error.main : theme.palette.divider}`,
        borderRadius: 1.5, backgroundColor: theme.palette.background.paper, outline: "none",
        "&:focus-visible": { borderColor: theme.palette.primary.main,
          boxShadow: `0 0 0 3px ${alpha(theme.palette.primary.main, 0.14)}` },
      })}>
      {!required && <option value="">{emptyLabel}</option>}
      {required && !value && <option value="" disabled>Selecione…</option>}
      {options.map(option => <option key={option.value} value={option.value}>{option.label}</option>)}
    </Box>
    {(error ?? helperText) && <Typography sx={{ mt: 0.5, fontSize: 12.5,
      color: error ? "error.main" : "text.secondary" }}>{error ?? helperText}</Typography>}
  </Box>;
}

type ScaledFieldProps = {
  label: string; value: number | null; onChange: (value: number | null) => void;
  required?: boolean; error?: string; helperText?: string; disabled?: boolean;
};

/** Campo de dinheiro em centavos inteiros, com máscara pt-BR. */
export function CurrencyField({ label, value, onChange, required, error, helperText, disabled }:
  ScaledFieldProps) {
  const [text, setText] = useState(value === null ? "" : formatCentsInput(value));
  const [invalid, setInvalid] = useState(false);
  useEffect(() => {
    setText(value === null ? "" : formatCentsInput(value));
    setInvalid(false);
  }, [value]);
  return <TextField label={label} value={text} required={required} disabled={disabled}
    onChange={event => {
      const next = event.target.value;
      setText(next);
      if (next.trim() === "") { setInvalid(false); onChange(null); return; }
      const cents = parseCents(next);
      setInvalid(cents === null);
      if (cents !== null) onChange(cents);
    }}
    onBlur={() => { if (value !== null) setText(formatCentsInput(value)); }}
    fullWidth error={invalid || Boolean(error)}
    helperText={invalid ? "Informe um valor válido, como 12,50." : (error ?? helperText)}
    InputProps={{ startAdornment: <InputAdornment position="start">R$</InputAdornment> }} />;
}

/** Campo de quantidade em milésimos, exibido com até três decimais. */
export function QuantityField({ label, value, onChange, required, error, helperText, disabled }:
  ScaledFieldProps) {
  const [text, setText] = useState(value === null ? "" : formatMilli(value));
  const [invalid, setInvalid] = useState(false);
  useEffect(() => {
    setText(value === null ? "" : formatMilli(value));
    setInvalid(false);
  }, [value]);
  return <TextField label={label} value={text} required={required} disabled={disabled}
    onChange={event => {
      const next = event.target.value;
      setText(next);
      if (next.trim() === "") { setInvalid(false); onChange(null); return; }
      const milli = parseMilli(next);
      setInvalid(milli === null);
      if (milli !== null) onChange(milli);
    }}
    onBlur={() => { if (value !== null) setText(formatMilli(value)); }}
    fullWidth error={invalid || Boolean(error)}
    helperText={invalid ? "Informe uma quantidade válida, como 1,5." : (error ?? helperText)} />;
}

export function BooleanField({ label, value, onChange, helperText }: {
  label: string; value: boolean; onChange: (value: boolean) => void; helperText?: string;
}) {
  return <Box>
    <FormControlLabel control={<Switch checked={value}
      onChange={event => onChange(event.target.checked)} />} label={label} />
    {helperText && <Typography sx={{ fontSize: 12.5, color: "text.secondary", ml: 1 }}>
      {helperText}</Typography>}
  </Box>;
}

export function ImageUpload({ value, onSelect, label = "Imagem", accept = "image/png,image/jpeg,image/webp" }: {
  value?: string | null; onSelect: (file: File | null) => void; label?: string; accept?: string;
}) {
  const inputRef = useRef<HTMLInputElement>(null);
  return <Box>
    <Typography sx={{ fontSize: 13, color: "text.secondary", mb: 0.75 }}>{label}</Typography>
    <Stack direction="row" spacing={2} alignItems="center">
      <Box sx={{ width: 84, height: 84, borderRadius: 2, border: 1, borderColor: "divider",
        backgroundColor: "background.default", overflow: "hidden", flex: "none",
        display: "grid", placeItems: "center", color: "text.secondary" }}>
        {value ? <Box component="img" src={value} alt="" sx={{ width: "100%", height: "100%",
          objectFit: "cover" }} /> : <CloudUploadOutlined />}
      </Box>
      <Stack spacing={0.5}>
        <Button variant="outlined" size="small" onClick={() => inputRef.current?.click()}>
          Escolher arquivo
        </Button>
        {value && <Button size="small" color="inherit" onClick={() => onSelect(null)}>
          Remover seleção
        </Button>}
        <Typography sx={{ fontSize: 12, color: "text.secondary" }}>
          PNG, JPEG ou WebP, até 5 MB.
        </Typography>
      </Stack>
    </Stack>
    <Box component="input" ref={inputRef} type="file" accept={accept} hidden
      onChange={event => {
        const file = event.target.files?.[0] ?? null;
        event.target.value = "";
        onSelect(file);
      }} />
  </Box>;
}
