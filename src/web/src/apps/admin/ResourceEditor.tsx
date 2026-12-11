import { useMemo, useState } from "react";
import { Box } from "@mui/material";
import { useQueries, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import type { FieldDef, ResourceDef } from "./resources";
import {
  BooleanField, CurrencyField, DateTimeField, EntityModal, FormField, QuantityField, SelectField,
} from "../../shared/components/admin/forms";
import { formatCentsInput, fromLocalInput, toLocalInput, parseCents } from "../../shared/components/admin/format";
import { useOperationsAuth } from "../operations/AuthContext";
import { lookupLabel as refLabel } from "./catalogLabels";

type FormValue = string | boolean | number | null;
type FormState = Record<string, FormValue>;

function initialForm(def: ResourceDef, row?: ResourceRow): FormState {
  const state: FormState = { active: row ? row.active !== false : true };
  for (const field of def.fields) {
    const raw = row?.[field.name];
    switch (field.kind) {
      case "boolean":
        state[field.name] = Boolean(raw);
        break;
      case "integer":
        state[field.name] = raw === null || raw === undefined ? "" : String(raw);
        break;
      case "money":
      case "quantity":
        state[field.name] = typeof raw === "number" ? raw : null;
        break;
      case "percent":
        state[field.name] = typeof raw === "number" ? formatCentsInput(raw) : "";
        break;
      case "datetime":
        state[field.name] = typeof raw === "string" ? toLocalInput(raw) : "";
        break;
      default:
        state[field.name] = raw === null || raw === undefined ? "" : String(raw);
    }
  }
  return state;
}

function buildInput(def: ResourceDef, form: FormState): Record<string, unknown> {
  const input: Record<string, unknown> = { active: form.active === true };
  for (const field of def.fields) {
    const value = form[field.name];
    switch (field.kind) {
      case "boolean":
        input[field.name] = value === true;
        break;
      case "integer":
        input[field.name] = String(value ?? "").trim() === "" ? null : Number(value);
        break;
      case "money":
      case "quantity":
        input[field.name] = value === null || value === undefined ? null : value;
        break;
      case "percent":
        input[field.name] = parseCents(String(value ?? ""));
        break;
      case "datetime":
        input[field.name] = fromLocalInput(String(value ?? ""));
        break;
      default:
        {
          const text = String(value ?? "").trim();
          input[field.name] = text === "" ? null : text;
        }
    }
  }
  return input;
}

function validate(def: ResourceDef, form: FormState): string {
  for (const field of def.fields) {
    const value = form[field.name];
    // Desmarcado é uma resposta válida: "Disponível: não" precisa gravar.
    const empty = value === null || value === undefined || value === "";
    if (field.required && empty) return `Informe: ${field.label}.`;
    if (empty) continue;
    if (field.kind === "integer" && !/^-?\d+$/.test(String(value))) {
      return `${field.label} deve ser um número inteiro.`;
    }
    if (field.kind === "percent" && parseCents(String(value)) === null) {
      return `${field.label} deve ser um número, como 2,99.`;
    }
    if (field.kind === "digits" && !/^\d+$/.test(String(value))) {
      return `${field.label} deve conter apenas dígitos.`;
    }
    if (field.kind === "text" && field.maxLength && String(value).length > field.maxLength) {
      return `${field.label} deve ter até ${field.maxLength} caracteres.`;
    }
  }
  const from = String(form.valid_from ?? "");
  const until = String(form.valid_until ?? "");
  // Mesmo formato AAAA-MM-DDTHH:mm: a ordem textual é a cronológica.
  if (from && until && until <= from) return "Vigente até deve ser posterior a Vigente desde.";
  return "";
}


/**
 * Editor genérico de um cadastro declarativo (ResourceDef) em modal. Usado pela ResourcePage e, em
 * contexto, por quem precisa criar/editar categoria, unidade etc. sem sair do fluxo: ao salvar devolve
 * a linha gravada para o chamador selecionar o registro criado.
 */
export function ResourceEditorDialog({ def, row, defaults, onClose, onSaved }: {
  def: ResourceDef;
  /** Linha em edição; ausente cria um registro novo. */
  row?: ResourceRow | null;
  /** Valores iniciais de um registro novo (por exemplo, o produto de um tamanho). */
  defaults?: Record<string, string>;
  onClose: () => void;
  onSaved: (saved: ResourceRow, created: boolean) => void;
}) {
  const auth = useOperationsAuth();
  const queryClient = useQueryClient();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const ownerId = def.scope === "company" ? companyId : establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes(`${def.permission}.read`);
  const editing = row ?? null;
  const [form, setForm] = useState<FormState>(() => {
    const base = initialForm(def, row ?? undefined);
    return { ...base, ...(editing ? {} : defaults) };
  });
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);
  const end = def.feminine ? "a" : "o";

  const referenceFields = useMemo(() => {
    const seen = new Set<string>();
    return def.fields.filter(field => {
      if (field.kind !== "reference" || !field.reference) return false;
      const key = `${field.reference.scope}:${field.reference.route}`;
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    });
  }, [def]);

  const referenceQueries = useQueries({
    queries: referenceFields.map(field => {
      const ref = field.reference!;
      const owner = ref.scope === "company" ? companyId : establishmentId;
      return {
        queryKey: ["admin-ref", ref.scope, owner, ref.route],
        queryFn: () => adminApi.lookup(token!, ref.scope, owner, ref.route),
        enabled: canRead && Boolean(token) && Boolean(owner),
        staleTime: 0,
      };
    }),
  });

  const options = useMemo(() => {
    const map = new Map<string, Array<{ value: string; label: string; row: ResourceRow }>>();
    referenceFields.forEach((field, index) => {
      const ref = field.reference!;
      const key = `${ref.scope}:${ref.route}`;
      const rows = referenceQueries[index]?.data ?? [];
      map.set(key, rows.map(item => ({ value: item.id, label: refLabel(item), row: item })));
    });
    return map;
  }, [referenceFields, referenceQueries]);

  async function save() {
    const problem = validate(def, form);
    if (problem) { setFormError(problem); return; }
    setBusy(true);
    setFormError("");
    try {
      const input = buildInput(def, form);
      const saved = editing
        ? await adminApi.update(token!, def.scope, ownerId, def.route, editing.id, input, Number(editing.version ?? 1))
        : await adminApi.create(token!, def.scope, ownerId, def.route, input);
      await queryClient.invalidateQueries({ queryKey: ["admin-ref"] });
      await queryClient.invalidateQueries({ queryKey: ["catalog"] });
      onSaved(saved, !editing);
    } catch (failure) {
      setFormError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
      setBusy(false);
    }
  }

  function setField(name: string, value: FormValue) {
    setForm(current => {
      const next = { ...current, [name]: value };
      // Campo que depende de outro (tamanho -> produto): ao trocar o pai, descarta o valor que deixou de valer.
      for (const dependent of def.fields) {
        const link = dependent.reference?.dependsOn;
        if (!link || link.formField !== name || !next[dependent.name]) continue;
        const key = `${dependent.reference!.scope}:${dependent.reference!.route}`;
        const stillValid = (options.get(key) ?? []).some(option => option.value === next[dependent.name]
          && String(option.row[link.rowField] ?? "") === String(value ?? ""));
        if (!stillValid) next[dependent.name] = "";
      }
      return next;
    });
  }

  function renderField(field: FieldDef) {
    const value = form[field.name];
    switch (field.kind) {
      case "boolean":
        return <BooleanField key={field.name} label={field.label} value={value === true}
          onChange={next => setField(field.name, next)} helperText={field.helper} />;
      case "money":
        return <CurrencyField key={field.name} label={field.label}
          value={typeof value === "number" ? value : null}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} />;
      case "quantity":
        return <QuantityField key={field.name} label={field.label}
          value={typeof value === "number" ? value : null}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} />;
      case "choice":
      case "reference": {
        const link = field.reference?.dependsOn;
        const parent = link ? String(form[link.formField] ?? "") : "";
        const refOptions = field.reference
          ? (options.get(`${field.reference.scope}:${field.reference.route}`) ?? [])
            .filter(option => !link || (parent !== "" && String(option.row[link.rowField] ?? "") === parent))
          : field.options ?? [];
        return <SelectField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} options={refOptions}
          required={field.required} helperText={field.helper} />;
      }
      case "datetime":
        return <DateTimeField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} required={field.required}
          helperText={field.helper} defaultTime={field.defaultTime} />;
      default:
        return <FormField key={field.name} label={field.label} value={String(value ?? "")}
          onChange={next => setField(field.name, next)} required={field.required}
          maxLength={field.maxLength} helperText={field.helper} placeholder={field.placeholder}
          type={field.kind === "integer" ? "text" : "text"} />;
    }
  }

  const capital = def.singular.charAt(0).toUpperCase() + def.singular.slice(1);
  return <EntityModal open maxWidth="md"
    title={editing ? `Editar ${def.singular}` : `Nov${end} ${def.singular}`}
    description={def.description} busy={busy} error={formError}
    onClose={onClose} onSubmit={() => void save()}>
    <Box sx={{ display: "grid", gridTemplateColumns: { xs: "1fr", sm: "1fr 1fr" }, gap: 2 }}
      aria-label={capital}>
      {def.fields.map(renderField)}
      <BooleanField label="Ativo" value={form.active !== false}
        onChange={next => setField("active", next)}
        helperText="Registros inativos permanecem no histórico." />
    </Box>
  </EntityModal>;
}
