// Consultas compartilhadas do catálogo (editor de produto, Menu Builder e Drawer de perguntas).
// Mesma chave => mesma leitura em cache; depois de qualquer gravação, invalidar ["catalog"].
import { useQuery } from "@tanstack/react-query";
import type { ResourceRow } from "../../shared/api/admin";
import { useOperationsAuth } from "../operations/AuthContext";
import { adminApi } from "./adminApi";

export type CatalogRoute =
  | "categories" | "units" | "products" | "product-sizes" | "option-groups" | "option-group-items"
  | "product-option-groups" | "prices" | "menus" | "menu-items" | "product-availability";

const establishmentRoutes = new Set<CatalogRoute>(["prices", "menus", "menu-items", "product-availability"]);

export const isEstablishmentRoute = (route: CatalogRoute) => establishmentRoutes.has(route);

export function useCatalogLookup(route: CatalogRoute, enabled = true) {
  const auth = useOperationsAuth();
  const token = auth.token;
  const scope = isEstablishmentRoute(route) ? "establishment" : "company";
  const owner = scope === "company" ? (auth.selected?.company.id ?? "") : auth.establishmentId;
  return useQuery<ResourceRow[]>({
    queryKey: ["catalog", scope, owner, route],
    queryFn: () => adminApi.lookup(token!, scope, owner, route),
    enabled: enabled && Boolean(token) && Boolean(owner),
    staleTime: 0,
  });
}

export const text = (row: ResourceRow | null | undefined, field: string): string => {
  const value = row?.[field];
  return typeof value === "string" ? value : "";
};
