// Configuração das maquininhas da filial: ambiente, credenciais, terminais e formas integradas.
import { Alert, Button, FormControlLabel, MenuItem, Stack, Switch, TextField, Typography } from "@mui/material";
import { useEffect, useState } from "react";
import { ApiError } from "../../shared/api/client";
import { cardApi } from "../../features/payments/api";
import type { CardEnvironment, CardKind, CardSettings } from "../../features/payments/api";
import { createOrdersApi } from "../../features/orders/api";
import type { PaymentMethod } from "../../features/orders/api";
import { ErrorState, LoadingState, PageHeader, SectionCard } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

const ordersApi = createOrdersApi((input, init) => fetch(input, init));
const kinds: [CardKind, string][] = [["CREDIT", "Crédito"], ["DEBIT", "Débito"], ["PIX", "PIX"], ["VOUCHER", "Voucher"]];
type Terminal = { id?: string; name: string; serial_pos: string; active: boolean; simulator_key?: string | null };

export function CardPaymentsPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const establishmentId = auth.establishmentId ?? "";
  const companyId = auth.selected?.company.id ?? "";
  const [saved, setSaved] = useState<CardSettings | null>(null);
  const [methods, setMethods] = useState<PaymentMethod[]>([]);
  const [enabled, setEnabled] = useState(false);
  const [allowManual, setAllowManual] = useState(true);
  const [environment, setEnvironment] = useState<CardEnvironment>("simulation");
  const [storeToken, setStoreToken] = useState("");
  const [gatewayKey, setGatewayKey] = useState("");
  const [terminals, setTerminals] = useState<Terminal[]>([]);
  const [links, setLinks] = useState<Record<string, string>>({});
  const [error, setError] = useState("");
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);

  function show(value: CardSettings) {
    setSaved(value);
    setEnabled(value.enabled);
    setAllowManual(!value.block_manual);
    setEnvironment(value.environment);
    setTerminals((value.terminals ?? []).map(item => ({ ...item, serial_pos: item.serial_pos ?? "" })));
    setLinks(Object.fromEntries((value.methods ?? []).map(item => [item.payment_method_id, item.kind])));
    setStoreToken(""); setGatewayKey("");
  }

  useEffect(() => {
    if (!establishmentId || !companyId) return;
    setSaved(null); setError("");
    Promise.all([cardApi.settings(token, establishmentId), ordersApi.paymentMethods(token, companyId)])
      .then(([value, list]) => { setMethods(list.filter(item => !item.on_account && !item.allows_change)); show(value); })
      .catch((failure: unknown) => setError(failure instanceof ApiError ? failure.message : "Não foi possível carregar."));
  }, [token, establishmentId, companyId]);

  async function save() {
    setBusy(true); setError(""); setMessage("");
    try {
      show(await cardApi.save(token, establishmentId, {
        enabled, environment, block_manual: !allowManual,
        ...(storeToken.trim() ? { store_token: storeToken.trim() } : {}),
        ...(gatewayKey.trim() ? { gateway_key: gatewayKey.trim() } : {}),
        terminals: terminals.filter(item => item.name.trim()).map(item => ({
          ...(item.id ? { id: item.id } : {}), name: item.name.trim(), active: item.active,
          ...(item.serial_pos.trim() ? { serial_pos: item.serial_pos.trim() } : {}),
        })),
        methods: Object.entries(links).filter(([, kind]) => kind)
          .map(([payment_method_id, kind]) => ({ payment_method_id, kind: kind as CardKind })),
      }));
      setMessage("Configuração salva.");
    } catch (failure) {
      setError(failure instanceof ApiError ? failure.message : "Não foi possível salvar.");
    } finally { setBusy(false); }
  }

  const change = (index: number, patch: Partial<Terminal>) =>
    setTerminals(current => current.map((item, at) => at === index ? { ...item, ...patch } : item));

  return <>
    <PageHeader title="Maquininhas" description="Pagamento integrado por maquininha: Smart TEF ou simulador local." />
    {!saved && !error && <LoadingState />}
    {!saved && error && <ErrorState message={error} />}
    {saved && <Stack spacing={2}>
      {error && <Alert severity="error" role="alert">{error}</Alert>}
      {message && <Alert severity="success">{message}</Alert>}
      <SectionCard title="Integração">
        <Stack spacing={2}>
          <FormControlLabel label="Pagamento integrado habilitado nesta filial"
            control={<Switch checked={enabled} onChange={event => setEnabled(event.target.checked)} />} />
          <TextField select label="Ambiente" value={environment}
            onChange={event => setEnvironment(event.target.value as CardEnvironment)}>
            <MenuItem value="simulation">Simulação (sem validade financeira)</MenuItem>
            <MenuItem value="homologation">Smart TEF — homologação</MenuItem>
            <MenuItem value="production">Smart TEF — produção</MenuItem>
          </TextField>
          {environment !== "simulation" && <Stack direction={{ xs: "column", sm: "row" }} gap={1}>
            <TextField label="Token da loja" type="password" autoComplete="off" value={storeToken} sx={{ flex: 1 }}
              onChange={event => setStoreToken(event.target.value)}
              helperText={saved.has_credentials ? "Gravado. Preencha só para trocar." : "Fornecido pela Smart TEF."} />
            <TextField label="Token do gateway" type="password" autoComplete="off" value={gatewayKey} sx={{ flex: 1 }}
              onChange={event => setGatewayKey(event.target.value)} helperText="ocp-apim-subscription-key" />
          </Stack>}
        </Stack>
      </SectionCard>
      <SectionCard title="Terminais de pagamento"
        description="São as maquininhas; não confundir com os tablets das mesas.">
        <Stack spacing={2}>
          {terminals.map((terminal, index) => <Stack key={terminal.id ?? `new-${index}`} spacing={0.5}>
            <Stack direction={{ xs: "column", sm: "row" }} gap={1} alignItems={{ sm: "center" }}>
              <TextField label="Nome" value={terminal.name} inputProps={{ maxLength: 60 }} sx={{ flex: 1 }}
                onChange={event => change(index, { name: event.target.value })} />
              <TextField label="Número de série (serial_pos)" value={terminal.serial_pos} inputProps={{ maxLength: 40 }}
                sx={{ flex: 1 }} onChange={event => change(index, { serial_pos: event.target.value })} />
              <FormControlLabel label="Ativo" control={<Switch checked={terminal.active}
                onChange={event => change(index, { active: event.target.checked })} />} />
            </Stack>
            {saved.environment === "simulation" && saved.enabled && terminal.simulator_key && terminal.active &&
              <Typography variant="body2" sx={{ overflowWrap: "anywhere" }}>
                Maquininha virtual: <a href={`/maquininha/${terminal.simulator_key}`} target="_blank" rel="noreferrer">
                  {`${window.location.origin}/maquininha/${terminal.simulator_key}`}</a>
              </Typography>}
          </Stack>)}
          <Button variant="outlined" sx={{ alignSelf: "flex-start" }}
            onClick={() => setTerminals(current => [...current, { name: "", serial_pos: "", active: true }])}>
            Adicionar terminal
          </Button>
        </Stack>
      </SectionCard>
      <SectionCard title="Formas de pagamento integradas"
        description="Usa as formas já cadastradas. Dinheiro e fiado não passam pela maquininha.">
        <Stack spacing={2}>
          <FormControlLabel label="Permitir lançamento manual das formas integradas (contingência)"
            control={<Switch checked={allowManual} onChange={event => setAllowManual(event.target.checked)} />} />
          {methods.map(method => <TextField key={method.id} select label={method.description} value={links[method.id] ?? ""}
            onChange={event => setLinks(current => ({ ...current, [method.id]: event.target.value }))}>
            <MenuItem value="">Somente registro manual</MenuItem>
            {kinds.map(([code, label]) => <MenuItem key={code} value={code}>Maquininha — {label}</MenuItem>)}
          </TextField>)}
        </Stack>
      </SectionCard>
      <Button variant="contained" size="large" disabled={busy} onClick={() => void save()} sx={{ alignSelf: "flex-start" }}>
        {busy ? "Salvando..." : "Salvar"}
      </Button>
    </Stack>}
  </>;
}
