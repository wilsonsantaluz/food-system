import type { ReactElement } from "react";
import SpaceDashboardRounded from "@mui/icons-material/SpaceDashboardRounded";
import BusinessRounded from "@mui/icons-material/BusinessRounded";
import StorefrontRounded from "@mui/icons-material/StorefrontRounded";
import TuneRounded from "@mui/icons-material/TuneRounded";
import PeopleAltRounded from "@mui/icons-material/PeopleAltRounded";
import BadgeRounded from "@mui/icons-material/BadgeRounded";
import HandshakeRounded from "@mui/icons-material/HandshakeRounded";
import DeliveryDiningRounded from "@mui/icons-material/DeliveryDiningRounded";
import RestaurantMenuRounded from "@mui/icons-material/RestaurantMenuRounded";
import CategoryRounded from "@mui/icons-material/CategoryRounded";
import StraightenRounded from "@mui/icons-material/StraightenRounded";
import ListAltRounded from "@mui/icons-material/ListAltRounded";
import AddCircleOutlineRounded from "@mui/icons-material/AddCircleOutlineRounded";
import SellRounded from "@mui/icons-material/SellRounded";
import EventAvailableRounded from "@mui/icons-material/EventAvailableRounded";
import MenuBookRounded from "@mui/icons-material/MenuBookRounded";
import MeetingRoomRounded from "@mui/icons-material/MeetingRoomRounded";
import TableRestaurantRounded from "@mui/icons-material/TableRestaurantRounded";
import PointOfSaleRounded from "@mui/icons-material/PointOfSaleRounded";
import Inventory2Rounded from "@mui/icons-material/Inventory2Rounded";
import BalanceRounded from "@mui/icons-material/BalanceRounded";
import SwapHorizRounded from "@mui/icons-material/SwapHorizRounded";
import TrendingDownRounded from "@mui/icons-material/TrendingDownRounded";
import MoveDownRounded from "@mui/icons-material/MoveDownRounded";
import WarehouseRounded from "@mui/icons-material/WarehouseRounded";
import RuleRounded from "@mui/icons-material/RuleRounded";
import ScaleRounded from "@mui/icons-material/ScaleRounded";
import PlaylistAddCheckRounded from "@mui/icons-material/PlaylistAddCheckRounded";
import PrecisionManufacturingRounded from "@mui/icons-material/PrecisionManufacturingRounded";
import InsightsRounded from "@mui/icons-material/InsightsRounded";
import ReceiptLongRounded from "@mui/icons-material/ReceiptLongRounded";
import LocalShippingRounded from "@mui/icons-material/LocalShippingRounded";
import HelpOutlineRounded from "@mui/icons-material/HelpOutlineRounded";
import SettingsRounded from "@mui/icons-material/SettingsRounded";
import PhotoLibraryRounded from "@mui/icons-material/PhotoLibraryRounded";
import AccountBalanceWalletRounded from "@mui/icons-material/AccountBalanceWalletRounded";

/** Aba interna de um módulo (uma entidade/página). O caminho é a fonte de verdade da navegação. */
export type AdminNavItem = {
  label: string;
  path: string;
  icon: ReactElement;
  /** Permissão necessária para exibir a aba (prefixo de módulo, como "catalog"). */
  permission?: string;
  /** Recurso declarativo consumido pela ResourcePage. */
  resource?: string;
  /** Mantém a rota, mas fora do menu. */
  hidden?: boolean;
  /** Grupo visual dentro das abas do módulo (separa operação de cadastros). */
  group?: string;
};

/** Módulo de negócio exibido na barra lateral; os cadastros ficam nas abas internas. */
export type AdminNavModule = {
  key: string;
  label: string;
  path: string;
  icon: ReactElement;
  items: AdminNavItem[];
};

const icon = (node: ReactElement) => node;

/**
 * Navegação por módulos de negócio (não por entidade): o menu lateral mostra no máximo nove
 * destinos e cada módulo abre suas abas. Os caminhos históricos são preservados para manter
 * links diretos e favoritos funcionando.
 */
export const adminModules: AdminNavModule[] = [
  {
    key: "dashboard", label: "Dashboard", path: "/admin",
    icon: icon(<SpaceDashboardRounded fontSize="small" />),
    items: [
      { label: "Visão geral", path: "/admin", icon: <SpaceDashboardRounded fontSize="small" /> },
    ],
  },
  {
    key: "vendas", label: "Vendas", path: "/admin/gestao/vendas",
    icon: icon(<PointOfSaleRounded fontSize="small" />),
    items: [
      { label: "Vendas", path: "/admin/gestao/vendas",
        icon: <InsightsRounded fontSize="small" />, permission: "orders" },
      { label: "Equipe e comissão", path: "/admin/gestao/equipe",
        icon: <PeopleAltRounded fontSize="small" />, permission: "financial_reports" },
      { label: "Atendimentos", path: "/admin/salao/atendimentos",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "orders" },
    ],
  },
  {
    key: "catalogo", label: "Catálogo", path: "/admin/catalogo",
    icon: icon(<RestaurantMenuRounded fontSize="small" />),
    items: [
      // Quatro áreas de trabalho; os demais caminhos continuam roteados (hidden) para links e favoritos.
      { label: "Visão geral", path: "/admin/catalogo",
        icon: <RestaurantMenuRounded fontSize="small" />, permission: "catalog", hidden: true },
      { label: "Produtos", path: "/admin/catalogo/produtos",
        icon: <RestaurantMenuRounded fontSize="small" />, permission: "catalog",
        resource: "products" },
      { label: "Cardápios", path: "/admin/catalogo/cardapios",
        icon: <MenuBookRounded fontSize="small" />, permission: "menus" },
      { label: "Preços", path: "/admin/catalogo/precos",
        icon: <SellRounded fontSize="small" />, permission: "prices",
        resource: "prices" },
      { label: "Configurações do catálogo", path: "/admin/catalogo/configuracoes",
        icon: <SettingsRounded fontSize="small" />, permission: "catalog" },
      { label: "Gerenciar cardápios", path: "/admin/catalogo/cardapios/gerenciar",
        icon: <MenuBookRounded fontSize="small" />, permission: "menus", resource: "menus", hidden: true },
      { label: "Categorias", path: "/admin/catalogo/categorias",
        icon: <CategoryRounded fontSize="small" />, permission: "catalog",
        resource: "categories", hidden: true },
      { label: "Complementos", path: "/admin/catalogo/complementos",
        icon: <ListAltRounded fontSize="small" />, permission: "catalog",
        resource: "option-groups", hidden: true },
      { label: "Opções", path: "/admin/catalogo/opcoes",
        icon: <AddCircleOutlineRounded fontSize="small" />, permission: "catalog",
        resource: "option-group-items", hidden: true },
      { label: "Perguntas do produto", path: "/admin/catalogo/perguntas",
        icon: <HelpOutlineRounded fontSize="small" />, permission: "catalog",
        resource: "product-option-groups", hidden: true },
      { label: "Tamanhos do produto", path: "/admin/catalogo/tamanhos",
        icon: <StraightenRounded fontSize="small" />, permission: "catalog",
        resource: "product-sizes", hidden: true },
      { label: "Unidades", path: "/admin/catalogo/unidades",
        icon: <StraightenRounded fontSize="small" />, permission: "catalog",
        resource: "units", hidden: true },
      { label: "Itens do cardápio", path: "/admin/catalogo/itens-cardapio",
        icon: <MenuBookRounded fontSize="small" />, permission: "menus",
        resource: "menu-items", hidden: true },
      { label: "Regiões de entrega", path: "/admin/catalogo/regioes-entrega",
        icon: <DeliveryDiningRounded fontSize="small" />, permission: "delivery_zones",
        resource: "delivery-zones", hidden: true },
      { label: "Disponibilidade", path: "/admin/catalogo/disponibilidade",
        icon: <EventAvailableRounded fontSize="small" />, permission: "availability",
        resource: "product-availability", hidden: true },
      { label: "Montar cardápio", path: "/admin/catalogo/montar",
        icon: <MenuBookRounded fontSize="small" />, permission: "catalog", hidden: true },
      { label: "Imagens", path: "/admin/catalogo/imagens",
        icon: <PhotoLibraryRounded fontSize="small" />, permission: "catalog", hidden: true },
    ],
  },
  {
    key: "salao", label: "Salão", path: "/admin/salao/mapa",
    icon: icon(<TableRestaurantRounded fontSize="small" />),
    items: [
      { label: "Mapa de mesas", path: "/admin/salao/mapa",
        icon: <TableRestaurantRounded fontSize="small" />, permission: "floor" },
      { label: "Mesas", path: "/admin/salao/mesas",
        icon: <TableRestaurantRounded fontSize="small" />, permission: "floor",
        resource: "tables" },
      { label: "Ambientes", path: "/admin/salao/ambientes",
        icon: <MeetingRoomRounded fontSize="small" />, permission: "floor",
        resource: "rooms" },
      { label: "Cartões de comanda", path: "/admin/salao/cartoes",
        icon: <BadgeRounded fontSize="small" />, permission: "floor", resource: "tab-cards" },
      { label: "Terminais", path: "/admin/salao/terminais",
        icon: <PointOfSaleRounded fontSize="small" />, permission: "terminals" },
      { label: "Setores de produção", path: "/admin/salao/setores",
        icon: <TuneRounded fontSize="small" />, permission: "production_sectors",
        resource: "production-sectors" },
    ],
  },
  {
    key: "estoque", label: "Estoque", path: "/admin/estoque/visao-geral",
    icon: icon(<Inventory2Rounded fontSize="small" />),
    items: [
      { label: "Visão geral", path: "/admin/estoque/visao-geral", group: "Operação",
        icon: <InsightsRounded fontSize="small" />, permission: "stock" },
      { label: "Saldos", path: "/admin/estoque/saldos", group: "Operação",
        icon: <BalanceRounded fontSize="small" />, permission: "stock" },
      { label: "Entradas", path: "/admin/estoque/entradas", group: "Operação",
        icon: <MoveDownRounded fontSize="small" />, permission: "stock" },
      { label: "Movimentações", path: "/admin/estoque/movimentacoes", group: "Operação",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "stock" },
      { label: "Perdas e ajustes", path: "/admin/estoque/perdas", group: "Operação",
        icon: <TrendingDownRounded fontSize="small" />, permission: "stock" },
      { label: "Transferências", path: "/admin/estoque/transferencias", group: "Operação",
        icon: <SwapHorizRounded fontSize="small" />, permission: "stock" },
      { label: "Inventários", path: "/admin/estoque/inventarios", group: "Operação",
        icon: <PlaylistAddCheckRounded fontSize="small" />, permission: "stock" },
      { label: "Produção", path: "/admin/estoque/producao", group: "Operação",
        icon: <PrecisionManufacturingRounded fontSize="small" />, permission: "stock" },
      { label: "Depósitos", path: "/admin/estoque/depositos", group: "Cadastros",
        icon: <WarehouseRounded fontSize="small" />, permission: "stock",
        resource: "stock-warehouses" },
      { label: "Políticas", path: "/admin/estoque/politicas", group: "Cadastros",
        icon: <RuleRounded fontSize="small" />, permission: "stock",
        resource: "stock-policies" },
      { label: "Conversões", path: "/admin/estoque/conversoes", group: "Cadastros",
        icon: <ScaleRounded fontSize="small" />, permission: "stock",
        resource: "stock-conversions" },
      { label: "Fichas técnicas", path: "/admin/estoque/fichas", group: "Cadastros",
        icon: <Inventory2Rounded fontSize="small" />, permission: "stock",
        resource: "stock-recipes" },
      { label: "Insumos da ficha", path: "/admin/estoque/insumos", group: "Cadastros",
        icon: <ListAltRounded fontSize="small" />, permission: "stock",
        resource: "stock-recipe-lines" },
    ],
  },
  {
    key: "pessoas", label: "Pessoas", path: "/admin/administracao/clientes",
    icon: icon(<PeopleAltRounded fontSize="small" />),
    items: [
      { label: "Clientes", path: "/admin/administracao/clientes",
        icon: <HandshakeRounded fontSize="small" />, permission: "customers",
        resource: "customers" },
      { label: "Fornecedores", path: "/admin/administracao/fornecedores",
        icon: <LocalShippingRounded fontSize="small" />, permission: "suppliers",
        resource: "suppliers" },
      { label: "Endereços", path: "/admin/administracao/enderecos",
        icon: <DeliveryDiningRounded fontSize="small" />, permission: "customers",
        resource: "customer-addresses" },
      { label: "Usuários", path: "/admin/administracao/usuarios",
        icon: <PeopleAltRounded fontSize="small" />, permission: "users" },
      { label: "Perfis e permissões", path: "/admin/administracao/perfis",
        icon: <BadgeRounded fontSize="small" />, permission: "roles" },
      { label: "Equipe", path: "/admin/administracao/equipe",
        icon: <PeopleAltRounded fontSize="small" />, permission: "staff_roles" },
      { label: "Funções da equipe", path: "/admin/administracao/funcoes",
        icon: <BadgeRounded fontSize="small" />, permission: "staff_roles",
        resource: "staff-roles" },
    ],
  },
  {
    key: "financeiro", label: "Financeiro", path: "/admin/gestao/financeiro",
    icon: icon(<AccountBalanceWalletRounded fontSize="small" />),
    items: [
      { label: "Caixa e recebimentos", path: "/admin/gestao/financeiro",
        icon: <AccountBalanceWalletRounded fontSize="small" /> },
      { label: "Fiado", path: "/admin/gestao/fiado",
        icon: <HandshakeRounded fontSize="small" />, permission: "customers", hidden: true },
      { label: "Contas a pagar", path: "/admin/gestao/contas-pagar",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "payables" },
      { label: "Contas a receber", path: "/admin/gestao/contas-receber",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "receivables" },
      { label: "Taxas e prazos", path: "/admin/gestao/taxas",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "card_fee_rules",
        resource: "card-fee-rules" },
      { label: "Resultado (DRE)", path: "/admin/gestao/resultado",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "financial_reports" },
      { label: "Formas de pagamento", path: "/admin/gestao/formas-pagamento",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "payment_methods",
        resource: "payment-methods" },
      { label: "Categorias de contas", path: "/admin/gestao/categorias-contas",
        icon: <AccountBalanceWalletRounded fontSize="small" />, permission: "financial_categories",
        resource: "financial-categories" },
      { label: "Maquininhas", path: "/admin/gestao/maquininhas",
        icon: <AccountBalanceWalletRounded fontSize="small" /> },
    ],
  },
  {
    key: "fiscal", label: "Fiscal", path: "/admin/gestao/fiscal",
    icon: icon(<ReceiptLongRounded fontSize="small" />),
    items: [
      { label: "Documentos fiscais", path: "/admin/gestao/fiscal",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "fiscal" },
    ],
  },
  {
    key: "administracao", label: "Administração", path: "/admin/administracao/empresas",
    icon: icon(<SettingsRounded fontSize="small" />),
    items: [
      { label: "Empresas", path: "/admin/administracao/empresas",
        icon: <BusinessRounded fontSize="small" />, permission: "companies" },
      { label: "Filiais", path: "/admin/administracao/filiais",
        icon: <StorefrontRounded fontSize="small" />, permission: "establishments" },
      { label: "Grupos econômicos", path: "/admin/administracao/grupos",
        icon: <HandshakeRounded fontSize="small" />, permission: "groups" },
      { label: "Configurações", path: "/admin/administracao/configuracoes",
        icon: <SettingsRounded fontSize="small" /> },
    ],
  },
];

/** Todas as abas de todos os módulos, na ordem de exibição. */
export const adminNavItems: AdminNavItem[] = adminModules.flatMap(module => module.items);

/** Aba visível para o conjunto de permissões informado (prefixo "<permission>.read"). */
export function canSeeItem(item: AdminNavItem, permissions: readonly string[]): boolean {
  return !item.hidden && (!item.permission || permissions.includes(`${item.permission}.read`));
}

/** Módulos com pelo menos uma aba visível, já filtrados pelas permissões do perfil. */
export function visibleModules(permissions: readonly string[]): AdminNavModule[] {
  return adminModules
    .map(module => ({ ...module, items: module.items.filter(item => canSeeItem(item, permissions)) }))
    .filter(module => module.items.length > 0);
}

/** Módulo dono do caminho atual (exato para /admin, por prefixo para o restante; abas ocultas contam). */
export function moduleForPath(pathname: string, permissions: readonly string[]):
AdminNavModule | undefined {
  const modules = visibleModules(permissions);
  const items = adminModules.flatMap(module => module.items
    .filter(item => !item.permission || permissions.includes(`${item.permission}.read`))
    .map(item => ({ key: module.key, item })));
  const candidates = items.filter(({ item }) => item.path === "/admin"
    ? pathname === "/admin" || pathname === "/admin/"
    : pathname === item.path || pathname.startsWith(`${item.path}/`));
  candidates.sort((left, right) => right.item.path.length - left.item.path.length);
  return modules.find(module => module.key === candidates[0]?.key) ?? modules[0];
}
