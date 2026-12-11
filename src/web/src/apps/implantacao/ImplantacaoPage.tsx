import { useEffect, useState } from "react";
import type { ReactNode } from "react";
import {
  Alert, Box, Button, Chip, CircularProgress, IconButton, MenuItem, Paper, Stack, Step, StepButton,
  Stepper, TextField, Tooltip, Typography,
} from "@mui/material";
import DarkModeRounded from "@mui/icons-material/DarkModeRounded";
import LightModeRounded from "@mui/icons-material/LightModeRounded";
import LogoutRounded from "@mui/icons-material/LogoutRounded";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { ApiError } from "../../shared/api/client";
import type { ResourceRow } from "../../shared/api/admin";
import type { Theme } from "../../shared/theme/preference";
import { adminApi } from "../admin/adminApi";
import { useOperationsAuth } from "../operations/AuthContext";

const NEW = "__new";
const MAX_TABLES = 99;
const MAX_CARDS = 500;

const steps = ["Estrutura", "Salão e mesas", "Cartões-comanda", "Tablet", "Equipe", "Cardápio", "Concluir"] as const;

// Permissões sugeridas por função (só as que existem no escopo da filial entram no perfil).
const front = ["orders.read", "floor.read", "catalog.read", "menus.read", "prices.read", "availability.read",
  "service_requests.read", "service_requests.write", "customers.read", "payment_methods.read"];
const kitchen = ["orders.read", "production.read", "production.start", "production.complete"];
const suggestedPermissions: Record<string, string[] | "all"> = {
  waiter: [...front, "orders.write", "orders.open_table"],
  attendant: [...front, "orders.write"],
  cashier: [...front, "orders.write", "orders.close", "payments.write", "cash.operate", "print_jobs.read"],
  cook: kitchen,
  bartender: kitchen,
  delivery: ["orders.read"],
  manager: "all",
};

function message(failure: unknown): string {
  return failure instanceof ApiError ? failure.message
    : failure instanceof Error ? failure.message : "Falha inesperada.";
}

/** Escolha de um registro existente ou cadastro de um novo, no mesmo campo. */
function PickOrCreate({ label, rows, value, onChange, name, onName, disabled }: {
  label: string; rows: { id: string; name: string }[]; value: string; onChange: (value: string) => void;
  name: string; onName: (value: string) => void; disabled?: boolean;
}) {
  return <Stack spacing={1.5}>
    <TextField select size="small" label={label} value={value} disabled={disabled}
      onChange={event => onChange(event.target.value)}>
      {rows.map(row => <MenuItem key={row.id} value={row.id}>{row.name}</MenuItem>)}
      <MenuItem value={NEW}>+ Cadastrar novo</MenuItem>
    </TextField>
    {value === NEW && <TextField size="small" label={`Nome d${label === "Empresa" ? "a empresa" :
      label === "Filial" ? "a filial" : "o grupo econômico"}`}
    value={name} onChange={event => onName(event.target.value)} disabled={disabled}
    slotProps={{ htmlInput: { maxLength: 120 } }} required />}
  </Stack>;
}

export function ImplantacaoPage({ theme, onToggleTheme }: { theme: Theme; onToggleTheme: () => void }) {
  const auth = useOperationsAuth();
  const token = auth.token!;
  const queryClient = useQueryClient();
  const [step, setStep] = useState(0);

  const [groupId, setGroupId] = useState("");
  const [companyId, setCompanyId] = useState("");
  const [establishmentId, setEstablishmentId] = useState("");
  const [groupName, setGroupName] = useState("");
  const [companyName, setCompanyName] = useState("");
  const [establishmentName, setEstablishmentName] = useState("");

  const [roomName, setRoomName] = useState("Salão");
  const [tableCount, setTableCount] = useState("10");
  const [cardPrefix, setCardPrefix] = useState("REST-");
  const [cardCount, setCardCount] = useState("50");
  const [tabletName, setTabletName] = useState("Tablet do salão");
  const [pairing, setPairing] = useState<{ terminal: string; code: string; expires: string } | null>(null);

  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const groups = useQuery({
    queryKey: ["setup", "groups"],
    queryFn: () => adminApi.organizations(token, "economic-groups", { pageSize: 100, active: true }),
  });
  const companies = useQuery({
    queryKey: ["setup", "companies"],
    queryFn: () => adminApi.organizations(token, "companies", { pageSize: 100, active: true }),
  });
  const establishments = useQuery({
    queryKey: ["setup", "establishments"],
    queryFn: () => adminApi.organizations(token, "establishments", { pageSize: 100, active: true }),
  });

  const groupRows = groups.data?.data ?? [];
  const companyRows = (companies.data?.data ?? []).filter(row =>
    groupId === NEW || !groupId || row.economic_group_id === groupId);
  const establishmentRows = (establishments.data?.data ?? []).filter(row =>
    companyId === NEW || !companyId || row.company_id === companyId);

  // Sugere o primeiro registro existente; sem nenhum, já abre o campo de cadastro.
  useEffect(() => {
    if (groups.isSuccess && !groupId) setGroupId(groupRows[0]?.id ?? NEW);
  }, [groups.isSuccess, groupId, groupRows]);
  useEffect(() => {
    if (companies.isSuccess && groupId && !companyId) setCompanyId(companyRows[0]?.id ?? NEW);
  }, [companies.isSuccess, groupId, companyId, companyRows]);
  useEffect(() => {
    if (establishments.isSuccess && companyId && !establishmentId) {
      setEstablishmentId(establishmentRows[0]?.id ?? NEW);
    }
  }, [establishments.isSuccess, companyId, establishmentId, establishmentRows]);

  const ready = establishmentId !== "" && establishmentId !== NEW;
  const establishment = ready ? establishmentId : "";

  const rooms = useQuery({
    queryKey: ["setup", "rooms", establishment],
    queryFn: () => adminApi.lookup(token, "establishment", establishment, "rooms"),
    enabled: ready,
  });
  const tables = useQuery({
    queryKey: ["setup", "tables", establishment],
    queryFn: () => adminApi.lookup(token, "establishment", establishment, "tables"),
    enabled: ready,
  });
  const cards = useQuery({
    queryKey: ["setup", "cards", establishment],
    queryFn: () => adminApi.list(token, "establishment", establishment, "tab-cards", { pageSize: 1 }),
    enabled: ready,
  });
  const terminals = useQuery({
    queryKey: ["setup", "terminals", establishment],
    queryFn: () => adminApi.lookup(token, "establishment", establishment, "table-terminals"),
    enabled: ready,
  });

  const unitCompanyId = (establishments.data?.data ?? [])
    .find(row => row.id === establishment)?.company_id ?? "";
  const staffRoles = useQuery({
    queryKey: ["setup", "staff-roles", unitCompanyId],
    queryFn: () => adminApi.lookup(token, "company", unitCompanyId, "staff-roles"),
    enabled: ready && unitCompanyId !== "",
  });
  const profiles = useQuery({
    queryKey: ["setup", "profiles"],
    queryFn: () => adminApi.roles(token),
    enabled: ready,
  });
  const permissionCodes = useQuery({
    queryKey: ["setup", "permission-codes"],
    queryFn: () => adminApi.permissions(token),
    enabled: ready,
  });

  async function run(task: () => Promise<string>) {
    setBusy(true); setError(""); setNotice("");
    try {
      setNotice(await task());
    } catch (failure) {
      setError(message(failure));
    } finally {
      setBusy(false);
    }
  }

  function refresh(...keys: string[]) {
    return Promise.all(keys.map(key =>
      queryClient.invalidateQueries({ queryKey: ["setup", key] })));
  }

  function validName(value: string): boolean {
    return value.trim().length > 0 && value.trim().length <= 120;
  }

  // Cria só o que ainda não existe, na ordem; se parar no meio, o que já foi criado fica.
  function saveStructure() {
    void run(async () => {
      let group = groupId, company = companyId, unit = establishmentId;
      if (group === NEW) {
        if (!validName(groupName)) throw new Error("Informe o nome do grupo econômico.");
      }
      if (company === NEW && !validName(companyName)) throw new Error("Informe o nome da empresa.");
      if (unit === NEW && !validName(establishmentName)) throw new Error("Informe o nome da filial.");
      if (group === NEW) {
        group = (await adminApi.createOrganization(token, "economic-groups", { name: groupName.trim() })).id;
        setGroupId(group); setGroupName("");
        await refresh("groups");
      }
      if (company === NEW) {
        company = (await adminApi.createOrganization(token, "companies",
          { name: companyName.trim(), parentId: group })).id;
        setCompanyId(company); setCompanyName("");
        await refresh("companies");
      }
      if (unit === NEW) {
        unit = (await adminApi.createOrganization(token, "establishments",
          { name: establishmentName.trim(), parentId: company })).id;
        setEstablishmentId(unit); setEstablishmentName("");
        await refresh("establishments");
      }
      return "Estrutura salva. Pode seguir para o salão.";
    });
  }

  function saveFloor() {
    void run(async () => {
      const count = Number(tableCount);
      if (!Number.isInteger(count) || count < 0 || count > MAX_TABLES) {
        throw new Error(`Informe de 0 a ${MAX_TABLES} mesas.`);
      }
      if (count === 0) return "Nenhuma mesa criada.";
      const name = roomName.trim();
      if (!name) throw new Error("Informe o nome do ambiente (ex.: Salão).");
      let room = (rooms.data ?? []).find(item => String(item.name).toLowerCase() === name.toLowerCase());
      if (!room) room = await adminApi.create<ResourceRow>(token, "establishment", establishment, "rooms", { name });
      const existing = new Set((tables.data ?? []).map(item => String(item.identification)));
      let created = 0;
      for (let number = 1; number <= count; number += 1) {
        if (existing.has(String(number))) continue;
        await adminApi.create(token, "establishment", establishment, "tables",
          { room_id: room.id, identification: String(number) });
        created += 1;
      }
      await refresh("rooms", "tables");
      return created === 0 ? "Essas mesas já existem; nada novo foi criado."
        : `${created} ${created === 1 ? "mesa criada" : "mesas criadas"} em "${name}".`;
    });
  }

  function saveCards() {
    void run(async () => {
      const count = Number(cardCount);
      if (!Number.isInteger(count) || count < 0 || count > MAX_CARDS) {
        throw new Error(`Informe de 0 a ${MAX_CARDS} cartões.`);
      }
      if (count === 0) return "Nenhum cartão gerado.";
      if (!/^[A-Za-z0-9-]{1,12}$/.test(cardPrefix.trim())) {
        throw new Error("O prefixo deve ter até 12 letras, números ou hífen (ex.: REST-).");
      }
      const result = await adminApi.generateTabCards(token, establishment,
        { prefix: cardPrefix.trim(), from_number: 1, to_number: count, width: 3 });
      await refresh("cards");
      return `${result.created} cartões criados; ${result.skipped} já existiam.`;
    });
  }

  function pairTablet(terminal: ResourceRow | null) {
    void run(async () => {
      let target = terminal;
      if (!target) {
        if (!validName(tabletName)) throw new Error("Informe o nome do tablet.");
        target = await adminApi.create<ResourceRow>(token, "establishment", establishment, "table-terminals",
          { name: tabletName.trim() });
        await refresh("terminals");
      }
      const result = await adminApi.pairingCode(token, establishment, target.id);
      setPairing({ terminal: String(target.name ?? tabletName), code: result.code_display,
        expires: new Date(result.expires_at).toLocaleTimeString("pt-BR",
          { hour: "2-digit", minute: "2-digit" }) });
      return "Digite o código no tablet em até 10 minutos.";
    });
  }

  // Cria o perfil (escopo filial) sugerido para a função; o nome do perfil é o da função.
  function createProfile(role: ResourceRow) {
    void run(async () => {
      const name = String(role.name);
      const available = (permissionCodes.data ?? []).filter(item => item.scope_kind === "establishment")
        .map(item => item.code);
      const wanted = suggestedPermissions[String(role.code)];
      const permissions = wanted === "all" ? available
        : (wanted ?? ["orders.read"]).filter(code => available.includes(code));
      if (permissions.length === 0) throw new Error("Não há permissões disponíveis para este perfil.");
      await adminApi.createRole(token, { name, scopeKind: "establishment", permissions });
      await refresh("profiles");
      return `Perfil "${name}" criado com ${permissions.length} permissões. Ajuste em Perfis e permissões.`;
    });
  }

  function loadDemo() {
    void run(async () => {
      await adminApi.loadDemoData(token);
      await Promise.all([refresh("groups", "companies", "establishments", "rooms", "tables")]);
      return "Restaurante de demonstração carregado (cardápio, fotos, salão e mesas).";
    });
  }

  if (!auth.contexts?.installation) {
    return <Box sx={{ p: 4, maxWidth: 560, mx: "auto" }}>
      <Alert severity="warning" action={<Button color="inherit" onClick={() => void auth.signOut()}>
        Sair</Button>}>
        A implantação é feita pelo administrador da instalação. Entre com essa conta.
      </Alert>
    </Box>;
  }

  const form = (content: ReactNode, actions: ReactNode) => <Stack spacing={2.5}>
    {content}
    <Stack direction="row" spacing={1.5} alignItems="center">{actions}
      {busy && <CircularProgress size={20} />}</Stack>
  </Stack>;

  const needsEstablishment = <Alert severity="info">
    Cadastre ou escolha a filial na etapa Estrutura antes de continuar.
    <Button size="small" onClick={() => setStep(0)} sx={{ ml: 1 }}>Ir para Estrutura</Button>
  </Alert>;

  let content: ReactNode;
  if (step === 0) {
    content = form(<>
      <Typography color="text.secondary">
        Escolha o que já existe ou cadastre o que falta. Repetir esta etapa não duplica nada.
      </Typography>
      <PickOrCreate label="Grupo econômico" rows={groupRows} value={groupId} disabled={busy}
        onChange={value => { setGroupId(value); setCompanyId(""); setEstablishmentId(""); }}
        name={groupName} onName={setGroupName} />
      {groupId !== "" && <PickOrCreate label="Empresa" rows={companyRows} value={companyId} disabled={busy}
        onChange={value => { setCompanyId(value); setEstablishmentId(""); }}
        name={companyName} onName={setCompanyName} />}
      {companyId !== "" && <PickOrCreate label="Filial" rows={establishmentRows} value={establishmentId}
        disabled={busy} onChange={setEstablishmentId} name={establishmentName}
        onName={setEstablishmentName} />}
    </>, <>
      <Button variant="contained" disabled={busy || establishmentId === ""} onClick={saveStructure}>
        Salvar estrutura</Button>
      <Button disabled={!ready} onClick={() => setStep(1)}>Próximo</Button>
    </>);
  } else if (!ready) {
    content = needsEstablishment;
  } else if (step === 1) {
    content = form(<>
      <Typography color="text.secondary">
        {rooms.data?.length ?? 0} ambiente(s) e {tables.data?.length ?? 0} mesa(s) cadastrados. As mesas são
        numeradas de 1 até a quantidade; as que já existem são mantidas.
      </Typography>
      <TextField size="small" label="Nome do ambiente" value={roomName}
        onChange={event => setRoomName(event.target.value)} disabled={busy}
        slotProps={{ htmlInput: { maxLength: 80 } }} />
      <TextField size="small" label="Quantidade de mesas" value={tableCount} disabled={busy}
        onChange={event => setTableCount(event.target.value.replace(/\D/g, ""))}
        helperText={`De 0 a ${MAX_TABLES}.`} slotProps={{ htmlInput: { inputMode: "numeric" } }} />
    </>, <>
      <Button variant="contained" disabled={busy} onClick={saveFloor}>Criar mesas</Button>
      <Button onClick={() => setStep(2)}>Próximo</Button>
    </>);
  } else if (step === 2) {
    content = form(<>
      <Typography color="text.secondary">
        Cartões entregues ao cliente para identificar a comanda
        {cards.data ? ` (${cards.data.meta.total} cadastrados)` : ""}. Os números têm três dígitos:
        {" "}{cardPrefix.trim() || "REST-"}001, 002…
      </Typography>
      <TextField size="small" label="Prefixo" value={cardPrefix} disabled={busy}
        onChange={event => setCardPrefix(event.target.value)}
        slotProps={{ htmlInput: { maxLength: 12 } }} />
      <TextField size="small" label="Quantidade de cartões" value={cardCount} disabled={busy}
        onChange={event => setCardCount(event.target.value.replace(/\D/g, ""))}
        helperText={`De 0 a ${MAX_CARDS}. Cartões que já existem são ignorados.`}
        slotProps={{ htmlInput: { inputMode: "numeric" } }} />
    </>, <>
      <Button variant="contained" disabled={busy} onClick={saveCards}>Gerar cartões</Button>
      <Button onClick={() => setStep(3)}>Próximo</Button>
    </>);
  } else if (step === 3) {
    content = form(<>
      <Typography color="text.secondary">
        Crie o tablet e digite o código de pareamento nele (uso único, vale 10 minutos).
      </Typography>
      <TextField size="small" label="Nome do novo tablet" value={tabletName} disabled={busy}
        onChange={event => setTabletName(event.target.value)}
        slotProps={{ htmlInput: { maxLength: 120 } }} />
      {(terminals.data ?? []).length > 0 && <Stack spacing={1}>
        <Typography sx={{ fontWeight: 600 }}>Tablets já cadastrados</Typography>
        {(terminals.data ?? []).map(item => <Stack key={item.id} direction="row" spacing={1.5}
          alignItems="center">
          <Typography sx={{ flex: 1 }}>{String(item.name)}</Typography>
          <Button size="small" disabled={busy} onClick={() => pairTablet(item)}>Novo código</Button>
        </Stack>)}
      </Stack>}
      {pairing && <Alert severity="success">
        Código de <b>{pairing.terminal}</b>:
        <Typography component="div" sx={{ fontSize: 32, fontWeight: 700, letterSpacing: 4, my: 0.5 }}>
          {pairing.code}</Typography>
        Válido até {pairing.expires}.
      </Alert>}
    </>, <>
      <Button variant="contained" disabled={busy} onClick={() => pairTablet(null)}>
        Criar tablet e gerar código</Button>
      <Button onClick={() => setStep(4)}>Próximo</Button>
    </>);
  } else if (step === 4) {
    const profileNames = new Set((profiles.data ?? []).map(item => item.name.toLowerCase()));
    content = form(<>
      <Typography color="text.secondary">
        A função diz o que a pessoa é no restaurante; o perfil diz o que ela pode fazer. Estas funções já vêm
        prontas — crie o perfil sugerido de cada uma e depois vincule os usuários em Usuários. Só o perfil
        com a permissão <b>Abrir mesa</b> abre mesa (garçom e gerente, por padrão).
      </Typography>
      {(staffRoles.data ?? []).map(item => <Stack key={item.id} direction="row" spacing={1.5}
        alignItems="center">
        <Typography sx={{ flex: 1 }}>
          {String(item.name)}{item.commissioned ? ` — comissão ${(Number(item.commission_bps) / 100)
            .toLocaleString("pt-BR")}%` : ""}
        </Typography>
        {profileNames.has(String(item.name).toLowerCase())
          ? <Chip size="small" color="success" label="Perfil criado" />
          : <Button size="small" disabled={busy || !permissionCodes.data}
            onClick={() => createProfile(item)}>Criar perfil sugerido</Button>}
      </Stack>)}
      {staffRoles.isSuccess && (staffRoles.data ?? []).length === 0 && <Alert severity="info">
        Nenhuma função cadastrada. Cadastre em Administração → Funções da equipe.</Alert>}
    </>, <>
      <Button href="/admin/administracao/funcoes" target="_blank">Gerenciar funções</Button>
      <Button onClick={() => setStep(5)}>Próximo</Button>
    </>);
  } else if (step === 5) {
    content = form(<>
      <Typography color="text.secondary">
        Para testar o sistema, carregue um restaurante de demonstração (cardápio, fotos, salão e mesas).
        Repetir não duplica. Para o cardápio real, use <b>Catálogo → Montar cardápio</b> no administrativo.
      </Typography>
    </>, <>
      <Button variant="outlined" disabled={busy} onClick={loadDemo}>
        Carregar restaurante de demonstração</Button>
      <Button onClick={() => setStep(6)}>Próximo</Button>
    </>);
  } else {
    content = <Stack spacing={2}>
      <Typography color="text.secondary">
        Implantação básica pronta. Você pode voltar a qualquer etapa quando precisar.
      </Typography>
      <Stack direction="row" spacing={1.5} flexWrap="wrap" useFlexGap>
        <Button variant="contained" href="/admin">Abrir o administrativo</Button>
        <Button variant="outlined" href="/admin/administracao/perfis">Perfis e permissões</Button>
        <Button variant="outlined" href="/admin/administracao/usuarios">Usuários</Button>
        <Button variant="outlined" href="/pdv">PDV</Button>
      </Stack>
    </Stack>;
  }

  return <Box sx={{ minHeight: "100dvh", bgcolor: "background.default" }}>
    <Stack direction="row" alignItems="center" spacing={1.5} sx={{ px: { xs: 2, md: 4 }, py: 1.5,
      borderBottom: 1, borderColor: "divider", bgcolor: "background.paper" }}>
      <Typography variant="h6" sx={{ flex: 1 }}>Implantação</Typography>
      <Chip size="small" label={String(auth.contexts.display_name || auth.contexts.login)} />
      <Tooltip title={theme === "dark" ? "Tema claro" : "Tema escuro"}>
        <IconButton onClick={onToggleTheme} aria-label="Alternar tema">
          {theme === "dark" ? <LightModeRounded /> : <DarkModeRounded />}</IconButton>
      </Tooltip>
      <Tooltip title="Sair">
        <IconButton onClick={() => void auth.signOut()} aria-label="Sair"><LogoutRounded /></IconButton>
      </Tooltip>
    </Stack>
    <Box sx={{ maxWidth: 760, mx: "auto", p: { xs: 2, md: 4 } }}>
      <Stepper nonLinear activeStep={step} alternativeLabel sx={{ mb: 3 }}>
        {steps.map((label, index) => <Step key={label} completed={false}>
          <StepButton onClick={() => { setStep(index); setError(""); setNotice(""); }}>{label}</StepButton>
        </Step>)}
      </Stepper>
      <Paper variant="outlined" sx={{ p: { xs: 2, md: 3 } }}>
        <Typography variant="h6" sx={{ mb: 2 }}>{steps[step]}</Typography>
        {error && <Alert severity="error" onClose={() => setError("")} sx={{ mb: 2 }}>{error}</Alert>}
        {notice && <Alert severity="success" onClose={() => setNotice("")} sx={{ mb: 2 }}>{notice}</Alert>}
        {content}
      </Paper>
    </Box>
  </Box>;
}
