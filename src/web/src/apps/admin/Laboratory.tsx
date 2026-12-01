import { useEffect, useState } from "react";
import { AppShell, ConfirmDialog, DataTable, OrderSummary, PageHeader, ProductTile,
  Sidebar, StatCard, StatusBadge, TableTile, Topbar } from "./components";
import type { Status } from "./components";
import { nextTheme, readTheme, saveTheme } from "../../shared/theme/preference";
import type { Theme } from "../../shared/theme/preference";

const examples: { id: string; name: string; status: Status; label: string }[] = [
  { id: "01", name: "Mesa exemplo 01", status: "success", label: "Livre (fictício)" },
  { id: "02", name: "Mesa exemplo 02", status: "warning", label: "Em atendimento (fictício)" },
  { id: "03", name: "Mesa exemplo 03", status: "danger", label: "Atenção (fictício)" },
];

export function Laboratory() {
  const [theme, setTheme] = useState<Theme>("light");
  const [themeReady, setThemeReady] = useState(false);
  const [storageError, setStorageError] = useState("");
  const [filter, setFilter] = useState("");
  const [showDialog, setShowDialog] = useState(false);
  useEffect(() => {
    try { setTheme(readTheme(window.localStorage)); }
    catch { setStorageError("Não foi possível ler a preferência de tema neste navegador."); }
    setThemeReady(true);
  }, []);
  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    if (!themeReady) return;
    try { saveTheme(window.localStorage, theme); }
    catch { setStorageError("O tema foi aplicado, mas a preferência não pôde ser salva."); }
  }, [theme, themeReady]);
  const rows = examples.filter(row => row.name.toLocaleLowerCase("pt-BR").includes(filter.toLocaleLowerCase("pt-BR")));
  return <AppShell sidebar={<Sidebar />} topbar={<Topbar>
    <button type="button" aria-pressed={theme === "dark"} onClick={() => setTheme(nextTheme(theme))}>
      Tema {theme === "light" ? "claro" : "escuro"} · alternar</button></Topbar>}>
    <section id="overview"><PageHeader>Fundação do sistema de gestão. Componentes e cores provisórios para validação.</PageHeader>
      <p className="notice">Protótipo com dados fictícios. Nenhum dado operacional foi cadastrado.
        Nenhuma ação nesta tela cria mesas, produtos, pedidos ou pagamentos.</p>
      {storageError && <p role="alert">{storageError}</p>}
      <div className="grid"><StatCard label="Ambiente" value="Local" description="Demonstração sem acesso à API" />
        <StatCard label="Dados exibidos" value="Fictícios" description="Sem indicadores reais de operação" />
        <StatCard label="Identidade visual" value="Provisória" description="Aguardando validação com usuários" /></div>
    </section>
    <section id="tables"><h2>Mesas e produtos · exemplos</h2>
      <div className="grid">{examples.map(row => <TableTile key={row.id} label={row.name} status={row.status} statusLabel={row.label} />)}</div>
      <div className="grid"><ProductTile name="Prato demonstrativo" /><ProductTile name="Bebida demonstrativa" /></div>
    </section>
    <section id="components"><h2>Componentes para validação</h2>
      <div className="card"><label htmlFor="filter">Filtrar mesas fictícias</label>
        <input id="filter" type="search" value={filter} onChange={event => setFilter(event.target.value)} />
        <DataTable caption="Dados de demonstração · estados ainda não aprovados" rows={rows} rowKey={row => row.id}
          columns={[{ key: "name", label: "Exemplo", render: row => row.name },
            { key: "status", label: "Estado ilustrativo", render: row => <StatusBadge status={row.status}>{row.label}</StatusBadge> }]} />
      </div><OrderSummary /><button type="button" onClick={() => setShowDialog(true)}>Ver prévia de confirmação</button>
      {showDialog && <ConfirmDialog onClose={() => setShowDialog(false)} />}
    </section>
  </AppShell>;
}
