import type { ReactNode } from "react";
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

export type AdminNavItem = {
  label: string;
  path: string;
  icon: ReactNode;
  /** Permissão necessária para exibir o item (prefixo de módulo, como "catalog"). */
  permission?: string;
  /** Recurso declarativo consumido pela ResourcePage. */
  resource?: string;
};

export type AdminNavGroup = { label: string; items: AdminNavItem[] };

export const adminNavigation: AdminNavGroup[] = [
  {
    label: "Visão geral",
    items: [
      { label: "Dashboard", path: "/admin", icon: <SpaceDashboardRounded fontSize="small" /> },
    ],
  },
  {
    label: "Gestão",
    items: [
      { label: "Vendas", path: "/admin/gestao/vendas",
        icon: <InsightsRounded fontSize="small" />, permission: "orders" },
      { label: "Financeiro", path: "/admin/gestao/financeiro",
        icon: <AccountBalanceWalletRounded fontSize="small" /> },
      { label: "Fiscal", path: "/admin/gestao/fiscal",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "fiscal" },
    ],
  },
  {
    label: "Administração",
    items: [
      { label: "Empresas", path: "/admin/administracao/empresas",
        icon: <BusinessRounded fontSize="small" />, permission: "companies" },
      { label: "Filiais", path: "/admin/administracao/filiais",
        icon: <StorefrontRounded fontSize="small" />, permission: "establishments" },
      { label: "Grupos econômicos", path: "/admin/administracao/grupos",
        icon: <HandshakeRounded fontSize="small" />, permission: "groups" },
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
      { label: "Configurações", path: "/admin/administracao/configuracoes",
        icon: <SettingsRounded fontSize="small" /> },
    ],
  },
  {
    label: "Catálogo",
    items: [
      { label: "Produtos", path: "/admin/catalogo/produtos",
        icon: <RestaurantMenuRounded fontSize="small" />, permission: "catalog",
        resource: "products" },
      { label: "Categorias", path: "/admin/catalogo/categorias",
        icon: <CategoryRounded fontSize="small" />, permission: "catalog",
        resource: "categories" },
      { label: "Unidades", path: "/admin/catalogo/unidades",
        icon: <StraightenRounded fontSize="small" />, permission: "catalog",
        resource: "units" },
      { label: "Complementos", path: "/admin/catalogo/complementos",
        icon: <ListAltRounded fontSize="small" />, permission: "catalog",
        resource: "option-groups" },
      { label: "Opções", path: "/admin/catalogo/opcoes",
        icon: <AddCircleOutlineRounded fontSize="small" />, permission: "catalog",
        resource: "option-group-items" },
      { label: "Perguntas do produto", path: "/admin/catalogo/perguntas",
        icon: <HelpOutlineRounded fontSize="small" />, permission: "catalog",
        resource: "product-option-groups" },
      { label: "Preços", path: "/admin/catalogo/precos",
        icon: <SellRounded fontSize="small" />, permission: "prices",
        resource: "prices" },
      { label: "Disponibilidade", path: "/admin/catalogo/disponibilidade",
        icon: <EventAvailableRounded fontSize="small" />, permission: "availability",
        resource: "product-availability" },
      { label: "Cardápios", path: "/admin/catalogo/cardapios",
        icon: <MenuBookRounded fontSize="small" />, permission: "menus",
        resource: "menus" },
      { label: "Imagens", path: "/admin/catalogo/imagens",
        icon: <PhotoLibraryRounded fontSize="small" />, permission: "catalog" },
    ],
  },
  {
    label: "Salão",
    items: [
      { label: "Ambientes", path: "/admin/salao/ambientes",
        icon: <MeetingRoomRounded fontSize="small" />, permission: "floor",
        resource: "rooms" },
      { label: "Mesas", path: "/admin/salao/mesas",
        icon: <TableRestaurantRounded fontSize="small" />, permission: "floor",
        resource: "tables" },
      { label: "Mapa de mesas", path: "/admin/salao/mapa",
        icon: <TableRestaurantRounded fontSize="small" />, permission: "floor" },
      { label: "Atendimentos", path: "/admin/salao/atendimentos",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "orders" },
      { label: "Terminais", path: "/admin/salao/terminais",
        icon: <PointOfSaleRounded fontSize="small" />, permission: "terminals" },
      { label: "Setores de produção", path: "/admin/salao/setores",
        icon: <TuneRounded fontSize="small" />, permission: "production_sectors",
        resource: "production-sectors" },
    ],
  },
  {
    label: "Estoque",
    items: [
      { label: "Visão geral", path: "/admin/estoque/visao-geral",
        icon: <InsightsRounded fontSize="small" />, permission: "stock" },
      { label: "Saldos", path: "/admin/estoque/saldos",
        icon: <BalanceRounded fontSize="small" />, permission: "stock" },
      { label: "Movimentações", path: "/admin/estoque/movimentacoes",
        icon: <ReceiptLongRounded fontSize="small" />, permission: "stock" },
      { label: "Entradas", path: "/admin/estoque/entradas",
        icon: <MoveDownRounded fontSize="small" />, permission: "stock" },
      { label: "Perdas e ajustes", path: "/admin/estoque/perdas",
        icon: <TrendingDownRounded fontSize="small" />, permission: "stock" },
      { label: "Transferências", path: "/admin/estoque/transferencias",
        icon: <SwapHorizRounded fontSize="small" />, permission: "stock" },
      { label: "Inventários", path: "/admin/estoque/inventarios",
        icon: <PlaylistAddCheckRounded fontSize="small" />, permission: "stock" },
      { label: "Produção", path: "/admin/estoque/producao",
        icon: <PrecisionManufacturingRounded fontSize="small" />, permission: "stock" },
      { label: "Depósitos", path: "/admin/estoque/depositos",
        icon: <WarehouseRounded fontSize="small" />, permission: "stock",
        resource: "stock-warehouses" },
      { label: "Políticas", path: "/admin/estoque/politicas",
        icon: <RuleRounded fontSize="small" />, permission: "stock",
        resource: "stock-policies" },
      { label: "Conversões", path: "/admin/estoque/conversoes",
        icon: <ScaleRounded fontSize="small" />, permission: "stock",
        resource: "stock-conversions" },
      { label: "Fichas técnicas", path: "/admin/estoque/fichas",
        icon: <Inventory2Rounded fontSize="small" />, permission: "stock",
        resource: "stock-recipes" },
      { label: "Insumos da ficha", path: "/admin/estoque/insumos",
        icon: <ListAltRounded fontSize="small" />, permission: "stock",
        resource: "stock-recipe-lines" },
    ],
  },
];

// Ícones usados apenas por itens de menu administrativo futuro (empresas, filiais,
// usuários, perfis, fornecedores, garçons) permanecem exportados para reuso.
export const reservedIcons = {
  company: <BusinessRounded fontSize="small" />,
  branch: <StorefrontRounded fontSize="small" />,
  users: <PeopleAltRounded fontSize="small" />,
  roles: <BadgeRounded fontSize="small" />,
} as const;
