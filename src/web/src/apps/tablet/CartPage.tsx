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
import IconButton from "@mui/material/IconButton";
import Paper from "@mui/material/Paper";
import Stack from "@mui/material/Stack";
import Typography from "@mui/material/Typography";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import DeleteOutlineIcon from "@mui/icons-material/DeleteOutline";
import EditIcon from "@mui/icons-material/Edit";
import ShoppingBagIcon from "@mui/icons-material/ShoppingBag";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { orderBlocker, sendCart, submissionMessage } from "../../features/cart/api";
import type { Submission } from "../../features/cart/api";
import { cartCount, cartTotal, newKey, submissionItems, submissionKey } from "../../features/cart/cart";
import type { CartLine, PriceChange } from "../../features/cart/cart";
import { useCart } from "../../features/cart/CartContext";
import { canOrder, menuQueryKey } from "../../features/menu/api";
import type { TabletMenu, TabletMenuApi } from "../../features/menu/api";
import { useActivity } from "../../features/pwa/updatePolicy";
import { formatCents } from "../../shared/api/client";
import { ProductDialog, Stepper } from "./ProductDialog";
import { ProductPhoto } from "./ProductPhoto";
import { rememberTabCode } from "../../features/cart/recentCodes";
import { TabCodeField, useTabCodeEntry } from "./TabCodeEntry";
import type { TabCodeEntry } from "./TabCodeEntry";
import { terminalQueryKey } from "./queryKeys";

export type SendPhase =
  | { kind: "idle" }
  | { kind: "review" }
  | { kind: "sending" }
  | { kind: "sent"; submission: Submission }
  | { kind: "failed"; message: string; uncertain: boolean; lineIndex?: number }
  | { kind: "prices"; changes: PriceChange[] };

/**
 * Carrinho e envio (Fase 9.4). O carrinho só é esvaziado depois do 200/201 do servidor (ou do envio
 * encontrado pela chave após falha de rede). Mudança de preço mostra os valores novos e pede nova
 * confirmação. O botão de envio fica bloqueado durante o envio e reenviar usa a mesma chave.
 */
export function CartPage({ menuApi, onMenu, onOrders }: { menuApi: TabletMenuApi; onMenu: () => void;
  onOrders: () => void }) {
  const cart = useCart();
  const queryClient = useQueryClient();
  const menu = useQuery({ queryKey: menuQueryKey, queryFn: ({ signal }) => menuApi.menu(signal) });
  const [phase, setPhase] = useState<SendPhase>({ kind: "idle" });
  const [editing, setEditing] = useState<CartLine | null>(null);
  useActivity("submit", phase.kind === "sending");
  const blocked = orderBlocker(cart.attendance, cart.selfOpen, cart.codeRequired);
  const codeEntry = useTabCodeEntry(cart.api);

  async function send(scanned?: string) {
    // null: mesa sem comanda; com autoatendimento o servidor abre a mesa neste envio. Com cartões, a
    // comanda é a do código informado (confere antes: código errado não chega a ser enviado).
    const attendanceId = cart.codeRequired ? null : cart.attendance?.id ?? null;
    if (phase.kind === "sending" || (attendanceId === null && !cart.selfOpen && !cart.codeRequired) ||
      blocked !== "" || cart.state.lines.length === 0) return;
    let tabCode: string | null = null;
    if (cart.codeRequired) {
      tabCode = await codeEntry.confirm(scanned);
      if (tabCode === null) return;
    }
    const pending = submissionKey(cart.state, tabCode === null ? attendanceId : `card:${tabCode}`, newKey);
    cart.dispatch({ type: "pending", pending });
    setPhase({ kind: "sending" });
    const outcome = await sendCart(cart.api, { idempotency_key: pending.key, attendance_id: attendanceId,
      ...(tabCode === null ? {} : { tab_code: tabCode }), items: submissionItems(cart.state.lines) });
    if (outcome.kind === "sent") {
      cart.dispatch({ type: "clear" });
      if (tabCode !== null) rememberTabCode(tabCode, cart.ended);
      // O consumo do tablet passa a incluir o que acabou de ser enviado sem esperar o polling.
      cart.refreshAttendance();
      setPhase({ kind: "sent", submission: outcome.submission });
      return;
    }
    if (outcome.kind === "price_changed") {
      void queryClient.invalidateQueries({ queryKey: menuQueryKey });
      void queryClient.invalidateQueries({ queryKey: ["tablet", "options"] });
      setPhase({ kind: "prices", changes: outcome.changes });
      return;
    }
    const error = outcome.error;
    if (error.status === 401) {
      void queryClient.invalidateQueries({ queryKey: terminalQueryKey });
      return;
    }
    if (error.code === "attendance_closed" || error.code === "attendance_changed" ||
      error.code === "attendance_required") cart.refreshAttendance();
    if (error.code === "product_not_in_menu" || error.code === "product_without_price")
      void queryClient.invalidateQueries({ queryKey: menuQueryKey });
    setPhase({
      kind: "failed", uncertain: outcome.kind === "uncertain",
      message: outcome.kind === "uncertain"
        ? "Não conseguimos confirmar o envio. Seu pedido continua aqui; toque em Tentar novamente (ele não será duplicado)."
        : error.code === "attendance_required"
          ? "A mesa ainda não foi aberta. Chame o atendente para começar o seu pedido."
          : submissionMessage(error),
      lineIndex: "itemIndex" in error && typeof error.itemIndex === "number" ? error.itemIndex : undefined,
    });
  }

  if (phase.kind === "sent")
    return <SentView submission={phase.submission} onMenu={() => { setPhase({ kind: "idle" }); onMenu(); }}
      onOrders={() => { setPhase({ kind: "idle" }); onOrders(); }} />;
  return <>
    <CartView lines={cart.state.lines} menu={menu.data} blocked={blocked} phase={phase} notice={cart.notice}
      onClearNotice={cart.clearNotice} onMenu={onMenu}
      onQuantity={(lineId, quantity) => { cart.dispatch({ type: "quantity", lineId, quantity }); setPhase({ kind: "idle" }); }}
      onRemove={lineId => { cart.dispatch({ type: "remove", lineId }); setPhase({ kind: "idle" }); }}
      onEdit={setEditing} onReview={() => setPhase({ kind: "review" })} onRetry={() => void send()} />
    {phase.kind === "review" || phase.kind === "sending"
      ? <ReviewDialog lines={cart.state.lines} sending={phase.kind === "sending"} blocked={blocked}
          codeEntry={cart.codeRequired ? codeEntry : undefined}
          onCancel={() => setPhase({ kind: "idle" })} onConfirm={() => void send()} onScanned={code => void send(code)} />
      : null}
    {phase.kind === "prices" && <PriceChangeDialog lines={cart.state.lines} changes={phase.changes}
      onCancel={() => { cart.dispatch({ type: "prices", changes: phase.changes }); setPhase({ kind: "idle" }); }}
      onAccept={() => { cart.dispatch({ type: "prices", changes: phase.changes }); setPhase({ kind: "review" }); }} />}
    {editing && menu.data && <EditLine line={editing} menu={menu.data} menuApi={menuApi} blocked={blocked}
      onClose={() => setEditing(null)}
      onSave={line => { cart.dispatch({ type: "replace", lineId: editing.lineId, line }); setEditing(null);
        setPhase({ kind: "idle" }); }} />}
  </>;
}

function EditLine({ line, menu, menuApi, blocked, onClose, onSave }: {
  line: CartLine; menu: TabletMenu; menuApi: TabletMenuApi; blocked: string;
  onClose: () => void; onSave: (line: CartLine) => void;
}) {
  const item = menu.items.find(entry => entry.product_id === line.productId) ?? {
    product_id: line.productId, code: "", description: line.description, category: "", unit: "",
    available: false, amount_cents: null, image_url: line.imageUrl,
  };
  return <ProductDialog item={item} menuApi={menuApi} initial={line} blocked={blocked} onClose={onClose} onConfirm={onSave} />;
}

/** Texto das escolhas de uma linha: "Ao ponto · 2× Bacon (+ R$ 5,00)". */
export function optionsText(line: CartLine): string {
  const size = line.sizeName ? [line.sizeName] : [];
  return [...size, ...line.options.map(option => `${option.quantity > 1 ? `${option.quantity}× ` : ""}${option.description}` +
    (option.additionalCents > 0 ? ` (+ ${formatCents(option.additionalCents)})` : ""))].join(" · ");
}

/** Conteúdo do carrinho (sem busca de dados; usado também nos testes). */
export function CartView({ lines, menu, blocked, phase, notice, onClearNotice, onMenu, onQuantity, onRemove, onEdit,
  onReview, onRetry }: {
  lines: CartLine[]; menu?: TabletMenu; blocked: string; phase: SendPhase; notice: string; onClearNotice: () => void;
  onMenu: () => void; onQuantity: (lineId: string, quantity: number) => void; onRemove: (lineId: string) => void;
  onEdit: (line: CartLine) => void; onReview: () => void; onRetry: () => void;
}) {
  const unavailable = (line: CartLine) => {
    const item = menu?.items.find(entry => entry.product_id === line.productId);
    return menu !== undefined && (!item || !canOrder(item));
  };
  const blockedLines = lines.some(unavailable);
  return <Box sx={{ maxWidth: 880, mx: "auto", pb: lines.length > 0 ? 14 : 0 }}>
    <Typography variant="h2" component="h1" sx={{ mb: 2 }}>Seu pedido</Typography>
    {notice && <Alert severity="info" onClose={onClearNotice} sx={{ mb: 2 }}>{notice}</Alert>}
    {lines.length === 0
      ? <Box role="status" sx={{ textAlign: "center", mt: 6 }}>
          <ShoppingBagIcon sx={{ fontSize: 64, color: "text.disabled" }} aria-hidden />
          <Typography variant="h3" component="p" gutterBottom>Seu pedido está vazio</Typography>
          <Typography color="text.secondary" sx={{ fontSize: 18, mb: 3 }}>
            Escolha os produtos no cardápio. Eles aparecem aqui antes do envio para a cozinha.
          </Typography>
          <Button variant="contained" size="large" onClick={onMenu}>Ver cardápio</Button>
        </Box>
      : <Stack spacing={2}>
          {blocked && <Alert severity="warning">{blocked}</Alert>}
          {phase.kind === "failed" && <Alert severity={phase.uncertain ? "warning" : "error"} role="alert"
            action={phase.uncertain ? <Button color="inherit" onClick={onRetry}>Tentar novamente</Button> : undefined}>
            {phase.message}
          </Alert>}
          {lines.map((line, index) => <CartLineCard key={line.lineId} line={line}
            highlighted={phase.kind === "failed" && phase.lineIndex === index} unavailable={unavailable(line)}
            onQuantity={quantity => onQuantity(line.lineId, quantity)} onRemove={() => onRemove(line.lineId)}
            onEdit={() => onEdit(line)} />)}
        </Stack>}
    {lines.length > 0 && <Paper elevation={8} sx={{ position: "fixed", left: 0, right: 0, bottom: 56, zIndex: 3,
      px: { xs: 2, md: 3 }, py: 1.5 }}>
      <Box sx={{ maxWidth: 880, mx: "auto", display: "flex", alignItems: "center", gap: 2, flexWrap: "wrap" }}>
        <Box sx={{ flex: 1, minWidth: 160 }}>
          <Typography color="text.secondary">{cartCount(lines)} {cartCount(lines) === 1 ? "item" : "itens"}</Typography>
          <Typography sx={{ fontWeight: 700, fontSize: 24 }}>{formatCents(cartTotal(lines))}</Typography>
        </Box>
        <Button variant="outlined" size="large" onClick={onMenu} sx={{ minHeight: 56 }}>Continuar escolhendo</Button>
        <Button variant="contained" size="large" onClick={onReview} disabled={blocked !== "" || blockedLines ||
          phase.kind === "sending"} sx={{ minHeight: 56, px: 4 }}>Revisar e enviar</Button>
      </Box>
    </Paper>}
  </Box>;
}

function CartLineCard({ line, highlighted, unavailable, onQuantity, onRemove, onEdit }: {
  line: CartLine; highlighted: boolean; unavailable: boolean; onQuantity: (quantity: number) => void;
  onRemove: () => void; onEdit: () => void;
}) {
  return <Card variant="outlined" sx={{ p: 2, display: "flex", gap: 2, alignItems: "flex-start", flexWrap: "wrap",
    borderColor: highlighted || unavailable ? "error.main" : "divider", borderWidth: highlighted || unavailable ? 2 : 1 }}
    aria-label={line.description}>
    <ProductPhoto url={line.imageUrl} height={72} width={72} />
    <Box sx={{ flex: 1, minWidth: 200 }}>
      <Box sx={{ display: "flex", gap: 1, alignItems: "center", flexWrap: "wrap" }}>
        <Typography sx={{ fontWeight: 600, fontSize: 19 }}>{line.description}</Typography>
        {unavailable && <Chip size="small" color="error" label="Indisponível" />}
      </Box>
      {line.options.length > 0 && <Typography color="text.secondary" sx={{ fontSize: 16 }}>{optionsText(line)}</Typography>}
      {line.note && <Typography color="text.secondary" sx={{ fontSize: 16, fontStyle: "italic" }}>Obs.: {line.note}</Typography>}
      <Box sx={{ display: "flex", alignItems: "center", gap: 1, mt: 1, flexWrap: "wrap" }}>
        <Stepper value={line.quantity} min={1} max={99} onChange={onQuantity} label={`Quantidade de ${line.description}`} />
        <Button startIcon={<EditIcon />} onClick={onEdit} sx={{ minHeight: 48 }}>Editar</Button>
        <IconButton aria-label={`Remover ${line.description}`} onClick={onRemove} sx={{ width: 48, height: 48 }}>
          <DeleteOutlineIcon />
        </IconButton>
      </Box>
    </Box>
    <Typography sx={{ fontWeight: 700, fontSize: 20, ml: "auto" }}>{formatCents(line.totalCents)}</Typography>
  </Card>;
}

/** Revisão final: itens, total e a confirmação do envio. */
export function ReviewDialog({ lines, sending, blocked, codeEntry, onCancel, onConfirm, onScanned }: {
  lines: CartLine[]; sending: boolean; blocked: string; codeEntry?: TabCodeEntry; onCancel: () => void;
  onConfirm: () => void; onScanned?: (code: string) => void;
}) {
  return <Dialog open onClose={sending ? undefined : onCancel} fullWidth maxWidth="sm" aria-labelledby="revisao-titulo">
    <DialogTitle id="revisao-titulo" sx={{ fontSize: 24 }}>Confirme o seu pedido</DialogTitle>
    <DialogContent dividers>
      <Stack spacing={1.5} divider={<Divider flexItem />}>
        {lines.map(line => <Box key={line.lineId} sx={{ display: "flex", gap: 2 }}>
          <Typography sx={{ fontWeight: 700, minWidth: 36 }}>{line.quantity}×</Typography>
          <Box sx={{ flex: 1 }}>
            <Typography sx={{ fontWeight: 600 }}>{line.description}</Typography>
            {line.options.length > 0 && <Typography color="text.secondary" sx={{ fontSize: 15 }}>{optionsText(line)}</Typography>}
            {line.note && <Typography color="text.secondary" sx={{ fontSize: 15, fontStyle: "italic" }}>Obs.: {line.note}</Typography>}
          </Box>
          <Typography sx={{ fontWeight: 600 }}>{formatCents(line.totalCents)}</Typography>
        </Box>)}
      </Stack>
      <Box sx={{ display: "flex", justifyContent: "space-between", mt: 2 }}>
        <Typography sx={{ fontSize: 20, fontWeight: 700 }}>Total</Typography>
        <Typography sx={{ fontSize: 20, fontWeight: 700 }}>{formatCents(cartTotal(lines))}</Typography>
      </Box>
      <Typography color="text.secondary" sx={{ mt: 1 }}>
        {codeEntry
          ? "Para enviar, leia o QR Code do seu cartão-comanda. O pedido vai direto para a cozinha e entra na sua comanda; depois de enviado, só o atendente pode alterá-lo."
          : "O pedido vai direto para a cozinha e entra na conta da mesa. Depois de enviado, só o atendente pode alterá-lo."}
      </Typography>
      {codeEntry && <Box sx={{ mt: 2 }}>
        <TabCodeField entry={codeEntry} disabled={sending} onScanned={code => onScanned?.(code)} />
      </Box>}
      {blocked && <Alert severity="warning" sx={{ mt: 2 }}>{blocked}</Alert>}
    </DialogContent>
    <DialogActions sx={{ p: 2, gap: 1 }}>
      <Button size="large" onClick={onCancel} disabled={sending} sx={{ minHeight: 56 }}>Voltar</Button>
      {codeEntry
        ? (sending || codeEntry.checking) && <Typography role="status" sx={{ display: "flex", alignItems: "center", gap: 1 }}>
            <CircularProgress size={22} /> {sending ? "Enviando seu pedido..." : "Conferindo o cartão..."}</Typography>
        : <Button size="large" variant="contained" onClick={onConfirm} disabled={sending || blocked !== ""}
            startIcon={sending ? <CircularProgress size={22} color="inherit" /> : undefined}
            sx={{ minHeight: 56, px: 4 }}>
            {sending ? "Enviando seu pedido..." : "Confirmar envio"}
          </Button>}
    </DialogActions>
  </Dialog>;
}

/** Preço vigente diferente do que o consumidor viu: mostra os novos valores e pede nova confirmação. */
export function PriceChangeDialog({ lines, changes, onCancel, onAccept }: {
  lines: CartLine[]; changes: PriceChange[]; onCancel: () => void; onAccept: () => void;
}) {
  return <Dialog open onClose={onCancel} fullWidth maxWidth="sm" aria-labelledby="precos-titulo">
    <DialogTitle id="precos-titulo" sx={{ fontSize: 24 }}>Os preços mudaram</DialogTitle>
    <DialogContent dividers>
      <Typography sx={{ mb: 2 }}>Alguns valores foram atualizados pelo restaurante. Nada foi enviado ainda.</Typography>
      <Stack spacing={1}>
        {changes.map(change => <Box key={change.index} sx={{ display: "flex", gap: 2, alignItems: "baseline" }}>
          <Typography sx={{ flex: 1, fontWeight: 600 }}>
            {lines[change.index]?.quantity}× {lines[change.index]?.description}
          </Typography>
          <Typography color="text.secondary" sx={{ textDecoration: "line-through" }}>
            {formatCents(change.expected_total_cents)}</Typography>
          <Typography sx={{ fontWeight: 700 }}>{formatCents(change.total_cents)}</Typography>
        </Box>)}
      </Stack>
    </DialogContent>
    <DialogActions sx={{ p: 2, gap: 1 }}>
      <Button size="large" onClick={onCancel} sx={{ minHeight: 56 }}>Revisar o pedido</Button>
      <Button size="large" variant="contained" onClick={onAccept} sx={{ minHeight: 56 }}>Aceitar novos valores</Button>
    </DialogActions>
  </Dialog>;
}

/** Confirmação inequívoca do servidor: número da comanda e itens enviados. */
export function SentView({ submission, onMenu, onOrders }: { submission: Submission; onMenu: () => void;
  onOrders: () => void }) {
  const main = submission.items.filter(item => item.kind === "product");
  return <Box role="status" sx={{ maxWidth: 640, mx: "auto", mt: 4, textAlign: "center" }}>
    <CheckCircleIcon color="success" sx={{ fontSize: 80 }} aria-hidden />
    <Typography variant="h2" component="h1" gutterBottom>Pedido enviado!</Typography>
    <Typography color="text.secondary" sx={{ fontSize: 18, mb: 3 }}>
      A cozinha já recebeu o seu pedido. Ele foi incluído na conta da mesa ({submission.tab_name ? `comanda ${submission.tab_name}` : `comanda ${submission.order_number}`}).
    </Typography>
    <Card variant="outlined" sx={{ p: 2, textAlign: "left", mb: 3 }}>
      <Stack spacing={1}>
        {main.map(item => <Box key={item.id} sx={{ display: "flex", gap: 2 }}>
          <Typography sx={{ fontWeight: 700, minWidth: 36 }}>{item.quantity}×</Typography>
          <Typography sx={{ flex: 1 }}>{item.description}</Typography>
        </Box>)}
      </Stack>
      <Divider sx={{ my: 1.5 }} />
      <Box sx={{ display: "flex", justifyContent: "space-between" }}>
        <Typography sx={{ fontWeight: 700 }}>Total enviado</Typography>
        <Typography sx={{ fontWeight: 700 }}>{formatCents(submission.total_cents)}</Typography>
      </Box>
    </Card>
    <Stack direction={{ xs: "column", sm: "row" }} spacing={2} justifyContent="center">
      <Button variant="contained" size="large" onClick={onOrders} sx={{ minHeight: 56, px: 4 }}>
        Acompanhar meu pedido</Button>
      <Button variant="outlined" size="large" onClick={onMenu} sx={{ minHeight: 56, px: 4 }}>Voltar ao cardápio</Button>
    </Stack>
  </Box>;
}

