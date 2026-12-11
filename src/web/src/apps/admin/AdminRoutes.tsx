import type { ComponentType } from "react";
import { Route, Routes } from "react-router-dom";
import type { Theme } from "../../shared/theme/preference";
import { useOperationsAuth } from "../operations/AuthContext";
import { LoginPage } from "../operations/LoginPage";
import { AdminShell } from "./AdminShell";
import { DashboardPage } from "./DashboardPage";
import { FloorMapPage } from "./FloorMapPage";
import { CompaniesPage, EconomicGroupsPage, EstablishmentsPage } from "./OrganizationsPage";
import { ConfiguracoesPage } from "./ConfiguracoesPage";
import { FiscalDocumentsPage } from "./FiscalDocumentsPage";
import { CashReportPage } from "./CashReportPage";
import { CardPaymentsPage } from "./CardPaymentsPage";
import { CustomerAccountsPage } from "./CustomerAccountsPage";
import { PayablesPage } from "./PayablesPage";
import { ReceivablesPage } from "./ReceivablesPage";
import { FinancialReportPage } from "./FinancialReportPage";
import { SalesReportPage } from "./SalesReportPage";
import { MontarCardapioPage } from "./MontarCardapioPage";
import { CatalogHomePage, CatalogSettingsPage } from "./CatalogPages";
import { DocsPage } from "./DocsPage";
import { SupportPage } from "./SupportPage";
import { ProductImagesPage } from "./ProductImagesPage";
import { ServiceBoardPage } from "./ServiceBoardPage";
import { ResourcePage } from "./ResourcePage";
import { RolesPage } from "./RolesPage";
import { StockBalancesPage } from "./StockBalancesPage";
import { StockCountsPage } from "./StockCountsPage";
import { StockIssuesPage } from "./StockIssuesPage";
import { StockMovementsPage } from "./StockMovementsPage";
import { StockOverviewPage } from "./StockOverviewPage";
import { StockProductionPage } from "./StockProductionPage";
import { StockReceiptsPage } from "./StockReceiptsPage";
import { StockTransfersPage } from "./StockTransfersPage";
import { TerminalsPage } from "./TerminalsPage";
import { TabCardsPage } from "./TabCardsPage";
import { UsersPage } from "./UsersPage";
import { StaffPage } from "./StaffPage";
import { StaffReportPage } from "./StaffReportPage";
import { adminNavItems } from "./navigation";
import { findResource } from "./resources";
import { EmptyState, PageHeader } from "../../shared/components/admin/primitives";

const stockCommandPages: Record<string, ComponentType> = {
  "/admin/estoque/visao-geral": StockOverviewPage,
  "/admin/estoque/saldos": StockBalancesPage,
  "/admin/estoque/movimentacoes": StockMovementsPage,
  "/admin/estoque/entradas": StockReceiptsPage,
  "/admin/estoque/perdas": StockIssuesPage,
  "/admin/estoque/transferencias": StockTransfersPage,
  "/admin/estoque/inventarios": StockCountsPage,
  "/admin/estoque/producao": StockProductionPage,
  "/admin/salao/mapa": FloorMapPage,
  "/admin/salao/atendimentos": ServiceBoardPage,
  "/admin/salao/terminais": TerminalsPage,
  "/admin/salao/cartoes": TabCardsPage,
  "/admin/administracao/empresas": CompaniesPage,
  "/admin/administracao/filiais": EstablishmentsPage,
  "/admin/administracao/grupos": EconomicGroupsPage,
  "/admin/administracao/usuarios": UsersPage,
  "/admin/administracao/perfis": RolesPage,
  "/admin/administracao/equipe": StaffPage,
  "/admin/administracao/configuracoes": ConfiguracoesPage,
  "/admin/catalogo/imagens": ProductImagesPage,
  "/admin/catalogo": CatalogHomePage,
  "/admin/catalogo/cardapios": MontarCardapioPage,
  "/admin/catalogo/configuracoes": CatalogSettingsPage,
  "/admin/catalogo/montar": MontarCardapioPage,
  "/admin/gestao/vendas": SalesReportPage,
  "/admin/gestao/equipe": StaffReportPage,
  "/admin/gestao/financeiro": CashReportPage,
  "/admin/gestao/fiado": CustomerAccountsPage,
  "/admin/gestao/contas-pagar": PayablesPage,
  "/admin/gestao/contas-receber": ReceivablesPage,
  "/admin/gestao/resultado": FinancialReportPage,
  "/admin/gestao/maquininhas": CardPaymentsPage,
  "/admin/gestao/fiscal": FiscalDocumentsPage,
};

function NotFoundPage() {
  return <>
    <PageHeader title="Página não encontrada"
      description="O endereço acessado não corresponde a uma tela do console administrativo." />
    <EmptyState title="Nada por aqui"
      description="Use o menu lateral para voltar a uma tela disponível." />
  </>;
}

function AdminRoutesContent() {
  const items = adminNavItems;
  return <Routes>
    <Route index element={<DashboardPage />} />
    <Route path="docs" element={<DocsPage />} />
    <Route path="suporte" element={<SupportPage />} />
    {items.map(item => {
      const CommandPage = stockCommandPages[item.path];
      if (CommandPage) return <Route key={item.path} path={item.path.replace(/^\/admin\/?/, "")}
        element={<CommandPage />} />;
      if (item.resource) {
        const def = findResource(item.resource);
        return <Route key={item.path} path={item.path.replace(/^\/admin\/?/, "")}
          element={<ResourcePage def={def} />} />;
      }
      return null;
    })}
    <Route path="*" element={<NotFoundPage />} />
  </Routes>;
}

/** Console administrativo: exige sessão com filial selecionada e permissões do contexto. */
export function AdminRoutes({ theme, onToggleTheme }: {
  theme: Theme;
  onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  if (auth.status !== "ready" || !auth.contexts || !auth.establishmentId) {
    return <LoginPage theme={theme} onToggleTheme={onToggleTheme} />;
  }
  return <AdminShell theme={theme} onToggleTheme={onToggleTheme}>
    <AdminRoutesContent />
  </AdminShell>;
}
