import Alert from "@mui/material/Alert";
import Box from "@mui/material/Box";
import Button from "@mui/material/Button";
import Card from "@mui/material/Card";
import Chip from "@mui/material/Chip";
import CircularProgress from "@mui/material/CircularProgress";
import Dialog from "@mui/material/Dialog";
import DialogActions from "@mui/material/DialogActions";
import DialogContent from "@mui/material/DialogContent";
import DialogTitle from "@mui/material/DialogTitle";
import Divider from "@mui/material/Divider";
import Stack from "@mui/material/Stack";
import Typography from "@mui/material/Typography";
import CancelIcon from "@mui/icons-material/Cancel";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import DoneAllIcon from "@mui/icons-material/DoneAll";
import HelpOutlineIcon from "@mui/icons-material/HelpOutline";
import ReceiptLongIcon from "@mui/icons-material/ReceiptLong";
import RoomServiceIcon from "@mui/icons-material/RoomService";
import ScheduleIcon from "@mui/icons-material/Schedule";
import SoupKitchenIcon from "@mui/icons-material/SoupKitchen";
import SupportAgentIcon from "@mui/icons-material/SupportAgent";
import { useState } from "react";
import type { ReactElement, ReactNode } from "react";
import { submissionMessage } from "../../features/cart/api";
import type { Attendance, AttendanceItem, ProductionStatus, ServiceKind, ServiceRequest } from "../../features/cart/api";
import { useCart } from "../../features/cart/CartContext";
import { recentTabCodes, rememberTabCode } from "../../features/cart/recentCodes";
import { ApiError, formatCents } from "../../shared/api/client";
import { TabCodeField, useTabCodeEntry } from "./TabCodeEntry";

// Fase 9.5: consumo ("Meus pedidos"), conta ("Minha conta") e chamados da mesa. Valores sempre os
// oficiais do servidor; o tablet não dá desconto, não cancela, não recebe e não fecha a comanda.

export type ConsumptionLine = AttendanceItem & { children: AttendanceItem[] };

/** Itens principais com os adicionais/inclusos logo abaixo, na ordem da comanda. */
export function groupConsumption(items: AttendanceItem[]): ConsumptionLine[] {
  return items.filter(item => item.parent_item_id === null)
    .map(item => ({ ...item, children: items.filter(child => child.parent_item_id === item.id) }));
}

export const serviceLabels: Record<ServiceKind, string> = {
  waiter: "Chamar garçom", bill: "Pedir a conta", help: "Preciso de ajuda",
};

export function requestStatusText(request: ServiceRequest): string {
  return request.status === "acknowledged" ? "O garçom já viu e está a caminho." : "Aguardando o garçom...";
}

export const productionLabels: Record<ProductionStatus, string> = {
  received: "Recebido",
  awaiting_preparation: "Aguardando preparo",
  preparing: "Em preparo",
  ready: "Pronto",
  partially_delivered: "Parcialmente entregue",
  delivered: "Entregue",
  cancelled: "Cancelado",
};

const productionColors: Record<ProductionStatus, "default" | "info" | "warning" | "success" | "error"> = {
  received: "default", awaiting_preparation: "info", preparing: "warning", ready: "success",
  partially_delivered: "info", delivered: "success", cancelled: "error",
};

const productionIcons: Record<ProductionStatus, ReactElement> = {
  received: <ReceiptLongIcon />, awaiting_preparation: <ScheduleIcon />, preparing: <SoupKitchenIcon />,
  ready: <CheckCircleIcon />, partially_delivered: <RoomServiceIcon />, delivered: <DoneAllIcon />,
  cancelled: <CancelIcon />,
};

/** Estado de preparo de um item ou do pedido inteiro, sempre com texto e ícone (nunca só cor). */
export function ProductionChip({ status, deliveredQuantity = 0, quantity = 1 }: {
  status: ProductionStatus; deliveredQuantity?: number; quantity?: number;
}) {
  const partial = status === "partially_delivered";
  return <Chip size="small" color={productionColors[status]} variant={status === "received" ? "outlined" : "filled"}
    icon={productionIcons[status]}
    label={partial && quantity > 1 ? `${productionLabels[status]} (${deliveredQuantity}/${quantity})`
      : productionLabels[status]} />;
}

const productionSteps = ["Recebido", "Em preparo", "Pronto", "Entregue"] as const;

/** Acompanhamento do pedido: etapas reais do servidor, sem percentual estimado nem previsão inventada. */
export function ProductionSummary({ status, deliveredQuantity = 0, quantity = 1 }: {
  status?: ProductionStatus; deliveredQuantity?: number; quantity?: number;
}) {
  if (!status) return null;
  const active = status === "received" || status === "awaiting_preparation" ? 0
    : status === "preparing" ? 1
    : status === "ready" ? 2
    : status === "delivered" ? 3
    : status === "partially_delivered" ? 2 : 0;
  const message = status === "received" ? "Recebemos o seu pedido."
    : status === "awaiting_preparation" ? "Aguardando a cozinha iniciar o preparo."
    : status === "preparing" ? "Seu pedido está em preparo."
    : status === "ready" ? "Seu pedido está pronto."
    : status === "partially_delivered" ? "Parte do pedido já foi entregue."
    : status === "delivered" ? "Pedido entregue. Bom apetite!"
    : "Este pedido foi cancelado. Fale com o atendente.";
  return <Card variant="outlined" sx={{ p: 2.5, mb: 2 }}>
    <Box sx={{ display: "flex", gap: 1.5, alignItems: "center", flexWrap: "wrap", mb: 2 }}>
      <Typography component="h2" sx={{ fontSize: 22, fontWeight: 700, flex: 1 }}>Acompanhe seu pedido</Typography>
      <ProductionChip status={status} deliveredQuantity={deliveredQuantity} quantity={quantity} />
    </Box>
    <Typography role="status" sx={{ fontSize: 18, mb: 2 }}>{message}</Typography>
    {status !== "cancelled" && <Box component="ol" aria-label="Etapas do pedido"
      sx={{ listStyle: "none", display: "flex", gap: 1, p: 0, m: 0, flexWrap: "wrap" }}>
      {productionSteps.map((label, index) => <Box component="li" key={label}
        aria-current={index === active ? "step" : undefined}
        sx={{ flex: "1 1 120px", display: "flex", alignItems: "center", gap: 1, minHeight: 44, px: 1.5,
          borderRadius: 2, border: 1, borderColor: index <= active ? "primary.main" : "divider",
          color: index <= active ? "primary.main" : "text.secondary",
          bgcolor: index === active ? "action.selected" : "transparent" }}>
        {index < active ? <CheckCircleIcon fontSize="small" /> : <Box aria-hidden sx={{ width: 20, height: 20,
          borderRadius: "50%", border: 2, borderColor: "currentColor" }} />}
        <Typography sx={{ fontSize: 16, fontWeight: index === active ? 700 : 500 }}>{label}</Typography>
      </Box>)}
    </Box>}
  </Card>;
}

/** Boas-vindas sem comanda aberta: o consumidor vê o cardápio e pode chamar o atendente. */
export function WelcomeBanner({ table, selfOpen = false, onCall }: {
  table: string; selfOpen?: boolean; onCall: () => void;
}) {
  return <Alert severity="info" icon={<RoomServiceIcon />} sx={{ mb: 3, alignItems: "center" }}
    action={<Button color="inherit" variant="outlined" onClick={onCall} sx={{ minHeight: 48 }}>Chamar garçom</Button>}>
    <Typography sx={{ fontWeight: 700, fontSize: 18 }}>Bem-vindo à mesa {table}!</Typography>
    {selfOpen ? "Escolha os itens no cardápio e envie o seu pedido por aqui."
      : "Veja o cardápio à vontade. Para começar a pedir, o atendente abre a mesa."}
  </Alert>;
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return <Box sx={{ maxWidth: 880, mx: "auto" }}>
    <Typography variant="h2" component="h1" sx={{ mb: 2 }}>{title}</Typography>
    {children}
  </Box>;
}

function NoAttendance({ onMenu }: { onMenu: () => void }) {
  return <Box role="status" sx={{ textAlign: "center", mt: 6 }}>
    <RoomServiceIcon sx={{ fontSize: 64, color: "text.disabled" }} aria-hidden />
    <Typography variant="h3" component="p" gutterBottom>A mesa ainda não foi aberta</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 18, mb: 3 }}>
      Quando o atendente abrir a mesa, os seus pedidos e a conta aparecem aqui.
    </Typography>
    <Button variant="contained" size="large" onClick={onMenu}>Ver cardápio</Button>
  </Box>;
}

/** "Meus pedidos": o consumo da mesa (sem dados da cozinha nem de funcionários). */
export function ConsumptionView({ attendance, onMenu, title = "Meus pedidos" }: {
  attendance: Attendance | null; onMenu: () => void; title?: string;
}) {
  if (!attendance) return <Section title={title}><NoAttendance onMenu={onMenu} /></Section>;
  const lines = groupConsumption(attendance.items);
  const productionLines = lines.filter(line => line.kind === "product");
  const delivered = productionLines.reduce((sum, line) => sum + (line.delivered_quantity ?? 0), 0);
  const quantity = productionLines.reduce((sum, line) => sum + line.quantity, 0);
  return <Section title={title}>
    {lines.length === 0
      ? <Box role="status" sx={{ textAlign: "center", mt: 4 }}>
          <Typography variant="h3" component="p" gutterBottom>Nenhum pedido ainda</Typography>
          <Button variant="contained" size="large" onClick={onMenu}>Ver cardápio</Button>
        </Box>
      : <Stack spacing={1.5}>
          <ProductionSummary status={attendance.production_status} deliveredQuantity={delivered} quantity={quantity} />
          {lines.map(line => <Card key={line.id} variant="outlined" sx={{ p: 2, display: "flex", gap: 2,
            alignItems: "flex-start", flexWrap: "wrap" }}>
            <Typography sx={{ fontWeight: 700, fontSize: 19, minWidth: 40 }}>{line.quantity}×</Typography>
            <Box sx={{ flex: 1, minWidth: 200 }}>
              <Typography sx={{ fontWeight: 600, fontSize: 19 }}>{line.description}</Typography>
              {line.children.length > 0 && <Typography color="text.secondary">
                {line.children.map(child => child.description).join(" · ")}</Typography>}
              {line.note && <Typography color="text.secondary" sx={{ fontStyle: "italic" }}>Obs.: {line.note}</Typography>}
              <Box sx={{ display: "flex", gap: 1, mt: 1, flexWrap: "wrap" }}>
                {line.kind === "product" && line.production_status
                  ? <ProductionChip status={line.production_status}
                      deliveredQuantity={line.delivered_quantity} quantity={line.quantity} />
                  : <Chip size="small" color={line.status === "sent" ? "success" : "default"}
                      label={line.status === "sent" ? "Na cozinha" : "Lançado pelo atendente"} />}
                <Chip size="small" variant="outlined" label={line.origin === "tablet" ? "Pelo tablet" : "Pelo atendente"} />
              </Box>
            </Box>
            <Typography sx={{ fontWeight: 700, fontSize: 19 }}>
              {formatCents(line.total_cents + line.children.reduce((sum, child) => sum + child.total_cents, 0))}
            </Typography>
          </Card>)}
          <Typography color="text.secondary" sx={{ textAlign: "right" }}>
            Consumo até agora: <strong>{formatCents(attendance.subtotal_cents)}</strong>
          </Typography>
        </Stack>}
  </Section>;
}

/** "Minha conta": totais oficiais, o que já foi pago e o que falta; pedir a conta ao atendente. */
export function BillView({ attendance, requests, busy, onBill, onMenu }: {
  attendance: Attendance | null; requests: ServiceRequest[]; busy: boolean; onBill: () => void; onMenu: () => void;
}) {
  if (!attendance) return <Section title="Minha conta"><NoAttendance onMenu={onMenu} /></Section>;
  const bill = requests.find(request => request.kind === "bill");
  const products = attendance.items.filter(item => item.parent_item_id === null && item.kind === "product");
  const delivered = products.reduce((sum, item) => sum + (item.delivered_quantity ?? 0), 0);
  const quantity = products.reduce((sum, item) => sum + item.quantity, 0);
  const rows: [string, number, boolean?][] = [
    ["Consumo", attendance.subtotal_cents],
    ["Taxa de serviço", attendance.service_fee_cents],
    ...(attendance.discount_cents > 0 ? [["Desconto", -attendance.discount_cents] as [string, number]] : []),
  ];
  return <Section title="Minha conta">
    {attendance.status === "closing" && <Alert severity="info" sx={{ mb: 2 }}>
      A conta está sendo fechada pelo atendente. Novos pedidos, só com ele.</Alert>}
    <Card variant="outlined" sx={{ p: 3 }}>
      <Stack spacing={1}>
        {attendance.production_status && <Box sx={{ display: "flex", justifyContent: "space-between",
          alignItems: "center", mb: 1, gap: 2 }}>
          <Typography sx={{ fontSize: 18 }}>Preparo</Typography>
          <ProductionChip status={attendance.production_status}
            deliveredQuantity={delivered} quantity={quantity} />
        </Box>}
        {rows.map(([label, cents]) => <Box key={label} sx={{ display: "flex", justifyContent: "space-between" }}>
          <Typography sx={{ fontSize: 18 }}>{label}</Typography>
          <Typography sx={{ fontSize: 18 }}>{cents < 0 ? `− ${formatCents(-cents)}` : formatCents(cents)}</Typography>
        </Box>)}
        <Divider />
        <Box sx={{ display: "flex", justifyContent: "space-between" }}>
          <Typography sx={{ fontSize: 22, fontWeight: 700 }}>Total</Typography>
          <Typography sx={{ fontSize: 22, fontWeight: 700 }}>{formatCents(attendance.total_cents)}</Typography>
        </Box>
        {attendance.paid_cents > 0 && <Box sx={{ display: "flex", justifyContent: "space-between" }}>
          <Typography sx={{ fontSize: 18 }}>Já pago</Typography>
          <Typography sx={{ fontSize: 18 }}>{formatCents(attendance.paid_cents)}</Typography>
        </Box>}
        <Box sx={{ display: "flex", justifyContent: "space-between" }}>
          <Typography sx={{ fontSize: 20, fontWeight: 700 }} color="primary">Falta pagar</Typography>
          <Typography sx={{ fontSize: 20, fontWeight: 700 }} color="primary">
            {formatCents(Math.max(0, attendance.balance_cents))}</Typography>
        </Box>
      </Stack>
    </Card>
    <Typography color="text.secondary" sx={{ mt: 2 }}>
      O pagamento é feito na maquininha: o garçom leva até a mesa, ou você paga no caixa. Cada comanda é paga separadamente. A taxa de serviço é opcional: combine no fechamento.
    </Typography>
    <Box sx={{ mt: 3, display: "flex", gap: 2, alignItems: "center", flexWrap: "wrap" }}>
      <Button variant="contained" size="large" startIcon={busy ? <CircularProgress size={22} color="inherit" /> : <ReceiptLongIcon />}
        disabled={busy || bill !== undefined} onClick={onBill} sx={{ minHeight: 56, px: 4 }}>
        {bill ? "Conta pedida" : "Pedir a conta"}
      </Button>
      {bill && <Typography role="status" sx={{ fontSize: 18 }}>{requestStatusText(bill)}</Typography>}
    </Box>
  </Section>;
}

/** Ações de chamado com as mensagens do servidor (409 = atendimento mudou: reconsulta). */
export function useServiceCalls() {
  const cart = useCart();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  async function run(action: () => Promise<unknown>, done: string) {
    if (busy) return;
    setBusy(true);
    setMessage("");
    try {
      await action();
      setMessage(done);
    } catch (error) {
      setMessage(error instanceof ApiError ? submissionMessage(error) : "Não foi possível registrar o chamado.");
    } finally {
      setBusy(false);
      cart.refreshAttendance();
    }
  }
  return {
    busy, message,
    call: (kind: ServiceKind) => run(() => cart.api.callService(kind, cart.attendance?.id ?? null),
      kind === "bill" ? "Conta pedida. O atendente traz em instantes." : "Chamado enviado. O atendente já foi avisado."),
    cancel: (id: string) => run(() => cart.api.cancelService(id), "Chamado cancelado."),
  };
}

/** Enquanto a mesa não respondeu: o título fica na tela (navegação estável) com o indicador. */
function Loading({ title }: { title: string }) {
  return <Section title={title}><CircularProgress aria-label="Consultando a mesa" /></Section>;
}

export function OrdersPage({ onMenu }: { onMenu: () => void }) {
  const cart = useCart();
  if (cart.attendance === undefined) return <Loading title="Meus pedidos" />;
  if (cart.codeRequired) return <OrdersByCode onMenu={onMenu} />;
  return <ConsumptionView attendance={cart.attendance} onMenu={onMenu} />;
}

/**
 * "Meus pedidos" com cartões-comanda: o consumo é por comanda, então o cliente escolhe uma das comandas
 * já usadas neste tablet (atalhos) ou informa/lê o código do seu cartão. Nada de outra comanda é mostrado
 * sem o código.
 */
export function OrdersByCode({ onMenu }: { onMenu: () => void }) {
  const cart = useCart();
  const entry = useTabCodeEntry(cart.api);
  const [found, setFound] = useState<{ code: string; attendance: Attendance | null } | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const recent = recentTabCodes(cart.ended);

  async function show(code: string) {
    setBusy(true);
    setMessage("");
    try {
      const state = await cart.api.tableState(undefined, code);
      rememberTabCode(code, cart.ended);
      setFound({ code, attendance: state.attendance });
    } catch (error) {
      setMessage(error instanceof ApiError ? submissionMessage(error) : "Não foi possível consultar a comanda.");
    } finally {
      setBusy(false);
    }
  }

  async function look(scanned?: string) {
    setMessage("");
    const code = await entry.confirm(scanned);
    if (code !== null) await show(code);
  }

  if (found) return <>
    {found.attendance
      ? <ConsumptionView attendance={found.attendance} onMenu={onMenu} title={`Meus pedidos · Comanda ${found.code}`} />
      : <Section title={`Meus pedidos · Comanda ${found.code}`}>
          <Box role="status" sx={{ textAlign: "center", mt: 4 }}>
            <Typography variant="h3" component="p" gutterBottom>Esta comanda ainda não tem pedidos</Typography>
            <Button variant="contained" size="large" onClick={onMenu}>Ver cardápio</Button>
          </Box>
        </Section>}
    <Box sx={{ maxWidth: 880, mx: "auto", mt: 2, display: "flex", gap: 1, flexWrap: "wrap" }}>
      <Button variant="outlined" disabled={busy} onClick={() => void show(found.code)} sx={{ minHeight: 48 }}>
        Atualizar</Button>
      <Button onClick={() => { setFound(null); entry.setCode(""); setMessage(""); }} sx={{ minHeight: 48 }}>
        Ver outra comanda</Button>
    </Box>
  </>;
  return <Section title="Meus pedidos">
    <Card variant="outlined" sx={{ p: 3, maxWidth: 520 }}>
      {recent.length > 0 && <Box sx={{ mb: 2 }}>
        <Typography sx={{ fontSize: 18, mb: 1 }}>Comandas usadas neste tablet</Typography>
        <Box sx={{ display: "flex", gap: 1, flexWrap: "wrap" }}>
          {recent.map(code => <Button key={code} variant="outlined" disabled={busy} onClick={() => void show(code)}
            sx={{ minHeight: 56, fontSize: 20, fontWeight: 700 }}>{code}</Button>)}
        </Box>
      </Box>}
      <Typography sx={{ fontSize: 18, mb: 2 }}>
        {recent.length > 0 ? "Ou informe o código de outro cartão-comanda." : "Informe o código do seu cartão-comanda para ver os pedidos dele."}
      </Typography>
      <TabCodeField entry={entry} disabled={busy} onSubmit={() => void look()} onScanned={code => void look(code)} />
      {message && <Alert severity="warning" sx={{ mt: 2 }}>{message}</Alert>}
      <Button variant="contained" size="large" disabled={busy || entry.checking || entry.code.trim() === ""}
        onClick={() => void look()} sx={{ mt: 2, minHeight: 56, px: 4 }}>Ver meus pedidos</Button>
    </Card>
  </Section>;
}

/**
 * "Minha conta" com cartões-comanda: a mesa não tem uma comanda só; o cliente informa o código do
 * seu cartão, vê a conta dessa comanda e pede o fechamento com o mesmo código.
 */
export function BillByCode({ onMenu }: { onMenu: () => void }) {
  const cart = useCart();
  const entry = useTabCodeEntry(cart.api);
  const [found, setFound] = useState<{ code: string; attendance: Attendance | null; requests: ServiceRequest[] } | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function look(scanned?: string) {
    setMessage("");
    const code = await entry.confirm(scanned);
    if (code === null) return;
    setBusy(true);
    try {
      const state = await cart.api.tableState(undefined, code);
      rememberTabCode(code, cart.ended);
      setFound({ code, attendance: state.attendance, requests: state.requests });
    } catch (error) {
      setMessage(error instanceof ApiError ? submissionMessage(error) : "Não foi possível consultar a comanda.");
    } finally {
      setBusy(false);
    }
  }

  async function askBill() {
    if (!found || busy) return;
    setBusy(true);
    setMessage("");
    try {
      await cart.api.callService("bill", null, found.code);
      setMessage("Conta pedida. O atendente traz em instantes.");
      const state = await cart.api.tableState(undefined, found.code);
      setFound({ code: found.code, attendance: state.attendance, requests: state.requests });
    } catch (error) {
      setMessage(error instanceof ApiError ? submissionMessage(error) : "Não foi possível registrar o chamado.");
    } finally {
      setBusy(false);
    }
  }

  if (found) return <>
    <BillView attendance={found.attendance} requests={found.requests} busy={busy} onBill={() => void askBill()}
      onMenu={onMenu} />
    {message && <Alert severity="info" sx={{ maxWidth: 880, mx: "auto", mt: 2 }}>{message}</Alert>}
    <Box sx={{ maxWidth: 880, mx: "auto", mt: 2 }}>
      <Button onClick={() => { setFound(null); entry.setCode(""); setMessage(""); }} sx={{ minHeight: 48 }}>
        Consultar outra comanda</Button>
    </Box>
  </>;
  return <Section title="Minha conta">
    <Card variant="outlined" sx={{ p: 3, maxWidth: 520 }}>
      <Typography sx={{ fontSize: 18, mb: 2 }}>
        Informe o código do seu cartão-comanda para ver a conta e pedir o fechamento.</Typography>
      <TabCodeField entry={entry} disabled={busy} onSubmit={() => void look()} onScanned={code => void look(code)} />
      {message && <Alert severity="warning" sx={{ mt: 2 }}>{message}</Alert>}
      <Button variant="contained" size="large" disabled={busy || entry.checking || entry.code.trim() === ""}
        onClick={() => void look()} sx={{ mt: 2, minHeight: 56, px: 4 }}>Ver minha conta</Button>
    </Card>
  </Section>;
}

export function BillPage({ onMenu }: { onMenu: () => void }) {
  const cart = useCart();
  const calls = useServiceCalls();
  if (cart.attendance === undefined) return <Loading title="Minha conta" />;
  if (cart.codeRequired) return <BillByCode onMenu={onMenu} />;
  return <>
    <BillView attendance={cart.attendance} requests={cart.requests} busy={calls.busy}
      onBill={() => void calls.call("bill")} onMenu={onMenu} />
    {calls.message && <Alert severity="info" sx={{ maxWidth: 880, mx: "auto", mt: 2 }}>{calls.message}</Alert>}
  </>;
}

/** Painel "Chamar garçom" (botão do cabeçalho): chamados abertos e os três tipos. */
export function ServicePanel({ requests, hasAttendance, busy, message, billByCode = false, onCall, onCancel }: {
  requests: ServiceRequest[]; hasAttendance: boolean; busy: boolean; message: string;
  /** Com cartões, a conta é pedida em "Minha conta", com o código da comanda. */
  billByCode?: boolean;
  onCall: (kind: ServiceKind) => void; onCancel: (id: string) => void;
}) {
  const icons: Record<ServiceKind, ReactNode> = {
    waiter: <SupportAgentIcon />, bill: <ReceiptLongIcon />, help: <HelpOutlineIcon />,
  };
  return <Stack spacing={2}>
    {requests.map(request => <Alert key={request.id} severity={request.status === "acknowledged" ? "success" : "info"}
      action={request.status === "pending"
        ? <Button color="inherit" disabled={busy} onClick={() => onCancel(request.id)}>Cancelar</Button> : undefined}>
      <strong>{serviceLabels[request.kind]}</strong>: {requestStatusText(request)}
    </Alert>)}
    {(["waiter", "bill", "help"] as ServiceKind[]).map(kind => {
      const open = requests.some(request => request.kind === kind);
      const byCode = kind === "bill" && billByCode;
      const unavailable = kind === "bill" && !hasAttendance && !byCode;
      return <Button key={kind} variant={kind === "waiter" ? "contained" : "outlined"} size="large" startIcon={icons[kind]}
        disabled={busy || open || unavailable || byCode} onClick={() => onCall(kind)} sx={{ minHeight: 60, fontSize: 18 }}>
        {serviceLabels[kind]}{open ? " (já chamado)" : unavailable ? " (mesa não aberta)" : byCode ? " (em Minha conta)" : ""}
      </Button>;
    })}
    {message && <Typography role="status" color="text.secondary">{message}</Typography>}
  </Stack>;
}

/** Aba fixa "Chamar garçom": os mesmos chamados do cabeçalho, com estado real do servidor. */
export function ServicePage() {
  const cart = useCart();
  const calls = useServiceCalls();
  if (cart.attendance === undefined) return <Loading title="Chamar garçom" />;
  return <Section title="Chamar garçom">
    <Typography color="text.secondary" sx={{ fontSize: 18, mb: 2 }}>
      Avise o garçom sem sair da mesa. O pedido de conta só fica disponível com a mesa aberta.
    </Typography>
    <Card variant="outlined" sx={{ p: 2.5 }}>
      <ServicePanel requests={cart.requests} hasAttendance={Boolean(cart.attendance)} busy={calls.busy}
        billByCode={cart.codeRequired}
        message={calls.message} onCall={kind => void calls.call(kind)} onCancel={id => void calls.cancel(id)} />
    </Card>
  </Section>;
}

export function ServiceDialog({ onClose }: { onClose: () => void }) {
  const cart = useCart();
  const calls = useServiceCalls();
  return <Dialog open onClose={onClose} fullWidth maxWidth="xs" aria-labelledby="chamado-titulo">
    <DialogTitle id="chamado-titulo" sx={{ fontSize: 24 }}>Atendimento</DialogTitle>
    <DialogContent>
      <ServicePanel requests={cart.requests} hasAttendance={Boolean(cart.attendance)} busy={calls.busy}
        billByCode={cart.codeRequired}
        message={calls.message} onCall={kind => void calls.call(kind)} onCancel={id => void calls.cancel(id)} />
    </DialogContent>
    <DialogActions sx={{ p: 2 }}>
      <Button size="large" onClick={onClose} sx={{ minHeight: 48 }}>Fechar</Button>
    </DialogActions>
  </Dialog>;
}
