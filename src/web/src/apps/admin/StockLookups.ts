import { useMemo } from "react";
import { useQuery } from "@tanstack/react-query";
import type { ResourceRow } from "../../shared/api/admin";
import { adminApi } from "./adminApi";
import { useOperationsAuth } from "../operations/AuthContext";

export type LookupOption = { value: string; label: string };

/** Depósitos, produtos e unidades usados pelos formulários de estoque. */
export function useStockLookups() {
  const auth = useOperationsAuth();
  const token = auth.token;
  const companyId = auth.selected?.company.id ?? "";
  const establishmentId = auth.establishmentId;
  const permissions = auth.contexts?.permissions ?? [];
  const canRead = permissions.includes("stock.read")
    || permissions.some(permission => permission.startsWith("stock."));
  const enabled = canRead && Boolean(token) && Boolean(companyId) && Boolean(establishmentId);

  const warehouses = useQuery({
    queryKey: ["admin-ref", "establishment", establishmentId, "stock-warehouses"],
    queryFn: () => adminApi.lookup(token!, "establishment", establishmentId, "stock-warehouses"),
    enabled, staleTime: 60_000,
  });
  const products = useQuery({
    queryKey: ["admin-ref", "company", companyId, "products"],
    queryFn: () => adminApi.lookup(token!, "company", companyId, "products"),
    enabled, staleTime: 60_000,
  });
  const units = useQuery({
    queryKey: ["admin-ref", "company", companyId, "units"],
    queryFn: () => adminApi.lookup(token!, "company", companyId, "units"),
    enabled, staleTime: 60_000,
  });

  const warehouseOptions = useMemo<LookupOption[]>(() => (warehouses.data ?? []).map(row => ({
    value: row.id,
    label: [row.code, row.name ?? row.description].filter(Boolean).join(" · ") || row.id,
  })), [warehouses.data]);

  const productOptions = useMemo<LookupOption[]>(() => (products.data ?? []).map(row => ({
    value: row.id,
    label: [row.code, row.description ?? row.name].filter(Boolean).join(" · ") || row.id,
  })), [products.data]);

  const unitOptions = useMemo<LookupOption[]>(() => (units.data ?? []).map(row => ({
    value: row.id,
    label: [row.code, row.description].filter(Boolean).join(" · ") || row.id,
  })), [units.data]);

  const defaultWarehouseId = useMemo(() => {
    const rows = warehouses.data ?? [];
    return (rows.find(row => row.is_default === true) ?? rows[0])?.id ?? "";
  }, [warehouses.data]);

  const productById = useMemo(() => {
    const map = new Map<string, ResourceRow>();
    for (const row of products.data ?? []) map.set(row.id, row);
    return map;
  }, [products.data]);

  const loading = warehouses.isLoading || products.isLoading || units.isLoading;
  const error = warehouses.error ?? products.error ?? units.error;

  return {
    companyId, establishmentId, canRead, loading, error,
    warehouseOptions, productOptions, unitOptions, defaultWarehouseId, productById,
    refresh: () => { void warehouses.refetch(); void products.refetch(); void units.refetch(); },
  };
}

/** Unidade padrão do produto, usada como unidade da linha de entrada. */
export function productUnitId(product: ResourceRow | undefined): string {
  return typeof product?.unit_id === "string" ? product.unit_id : "";
}
