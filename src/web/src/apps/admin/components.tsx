import { useId } from "react";
import type { ReactNode } from "react";

export function AppShell({ sidebar, topbar, children }: {
  sidebar: ReactNode; topbar: ReactNode; children: ReactNode;
}) {
  return <div className="app-shell"><a className="skip-link" href="#content">Ir ao conteúdo</a>
    {sidebar}<div>{topbar}<main id="content">{children}</main></div></div>;
}
export function Sidebar() {
  return <aside className="sidebar"><strong className="brand">RhemAlice-Food</strong>
    <small>Laboratório de interface</small><nav aria-label="Demonstração">
      <a href="#overview">Visão geral</a><a href="#tables">Mesas e produtos</a>
      <a href="#components">Componentes</a></nav><p>Protótipo local<br />Sem operações comerciais</p></aside>;
}
export function Topbar({ children }: { children: ReactNode }) {
  return <header className="topbar"><span>Fundação · Fase 2</span>{children}</header>;
}
export function PageHeader({ children }: { children: ReactNode }) {
  return <header><small>Demonstração visual</small><h1>RhemAlice-Food</h1><p>{children}</p></header>;
}
export type Status = "neutral" | "success" | "warning" | "danger";
export function StatusBadge({ status, children }: { status: Status; children: ReactNode }) {
  return <span className={`badge badge-${status}`}>{children}</span>;
}
export function StatCard({ label, value, description }: {
  label: string; value: string; description: string;
}) {
  return <article className="card"><span className="muted">{label}</span>
    <strong className="stat-value">{value}</strong><small>{description}</small></article>;
}
export function EmptyState({ title, children }: { title: string; children: ReactNode }) {
  return <div className="empty-state"><strong>{title}</strong><p>{children}</p></div>;
}
export type Column<T> = { key: string; label: string; render: (row: T) => ReactNode };
export function DataTable<T>({ caption, columns, rows, rowKey }: {
  caption: string; columns: Column<T>[]; rows: T[]; rowKey: (row: T) => string;
}) {
  return <div className="table-scroll"><table><caption>{caption}</caption>
    <thead><tr>{columns.map(column => <th key={column.key} scope="col">{column.label}</th>)}</tr></thead>
    <tbody>{rows.length === 0 ? <tr><td colSpan={columns.length}><EmptyState title="Nenhum exemplo encontrado">
      Ajuste o filtro para ver os dados fictícios.</EmptyState></td></tr> : rows.map(row =>
      <tr key={rowKey(row)}>{columns.map(column => <td key={column.key}>{column.render(row)}</td>)}</tr>)}</tbody>
  </table></div>;
}
export function TableTile({ label, status, statusLabel }: { label: string; status: Status; statusLabel: string }) {
  return <article className="tile"><strong>{label}</strong><StatusBadge status={status}>{statusLabel}</StatusBadge>
    <small>Exemplo fictício</small></article>;
}
export function ProductTile({ name }: { name: string }) {
  return <article className="tile"><strong>{name}</strong><small>Produto fictício · indisponível para venda</small></article>;
}
export function OrderSummary() {
  return <section className="card"><h3>Resumo visual de pedido</h3><EmptyState title="Sem itens operacionais">
    A estrutura visual aguarda contratos e regras de negócio.</EmptyState><small>Nenhum pedido criado ou persistido.</small></section>;
}
// Non-modal preview: the surrounding page remains available to keyboard users.
export function ConfirmDialog({ onClose }: { onClose: () => void }) {
  const titleId = useId();
  return <dialog open aria-labelledby={titleId} onCancel={event => { event.preventDefault(); onClose(); }}>
    <h3 id={titleId}>Exemplo de confirmação</h3><p>Prévia do componente. Nenhuma operação comercial será executada.</p>
    <button type="button" autoFocus onClick={onClose}>Fechar prévia</button></dialog>;
}
