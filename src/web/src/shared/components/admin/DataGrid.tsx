import type { ReactNode } from "react";
import {
  Box, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TableSortLabel,
} from "@mui/material";
import { EmptyState, ErrorState, LoadingState } from "./primitives";

export type Column<T> = {
  key: string;
  header: string;
  render: (row: T) => ReactNode;
  align?: "left" | "right" | "center";
  width?: number | string;
  sortable?: boolean;
};

export type SortState = { field: string; descending: boolean };

type DataGridProps<T> = {
  columns: Column<T>[];
  rows: T[];
  getKey: (row: T) => string;
  loading?: boolean;
  error?: string | null;
  onRetry?: () => void;
  emptyTitle?: string;
  emptyDescription?: ReactNode;
  emptyAction?: ReactNode;
  onRowClick?: (row: T) => void;
  rowActions?: (row: T) => ReactNode;
  sort?: SortState;
  onSortChange?: (sort: SortState) => void;
  /** Conteúdo abaixo da tabela, como paginação ou resumo. */
  footer?: ReactNode;
  /** Altura mínima para a grade ocupar a área útil da página. */
  minHeight?: number;
};

/** Grade administrativa: ocupa a área útil, cabeçalho fixo e rolagem só no corpo. */
export function DataGrid<T>({
  columns, rows, getKey, loading, error, onRetry, emptyTitle = "Nenhum registro encontrado",
  emptyDescription, emptyAction, onRowClick, rowActions, sort, onSortChange, footer, minHeight = 280,
}: DataGridProps<T>) {
  function toggleSort(column: Column<T>) {
    if (!column.sortable || !onSortChange) return;
    onSortChange({
      field: column.key,
      descending: sort?.field === column.key ? !sort.descending : false,
    });
  }

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <TableContainer sx={{ flex: 1, minHeight, overflow: "auto" }}>
      <Table stickyHeader size="small" aria-busy={loading ? true : undefined}>
        <TableHead>
          <TableRow>
            {columns.map(column => <TableCell key={column.key}
              align={column.align ?? "left"}
              sortDirection={sort?.field === column.key
                ? (sort.descending ? "desc" : "asc") : false}
              sx={{ width: column.width, whiteSpace: "nowrap", py: 1.5,
                backgroundColor: theme => theme.palette.background.paper }}>
              {column.sortable && onSortChange
                ? <TableSortLabel active={sort?.field === column.key}
                    direction={sort?.field === column.key && sort.descending ? "desc" : "asc"}
                    onClick={() => toggleSort(column)}>
                    {column.header}
                  </TableSortLabel>
                : column.header}
            </TableCell>)}
            {rowActions && <TableCell align="right" sx={{ width: 56,
              backgroundColor: theme => theme.palette.background.paper }}>
              <Box component="span" sx={{ position: "absolute", width: 1, height: 1,
                overflow: "hidden", clip: "rect(0 0 0 0)" }}>Ações</Box>
            </TableCell>}
          </TableRow>
        </TableHead>
        <TableBody>
          {rows.map(row => <TableRow key={getKey(row)} hover={Boolean(onRowClick)}
            onClick={onRowClick ? () => onRowClick(row) : undefined}
            sx={onRowClick ? { cursor: "pointer" } : undefined}>
            {columns.map(column => <TableCell key={column.key}
              align={column.align ?? "left"}
              sx={{ py: 1.25, fontSize: 14, verticalAlign: "middle" }}>
              {column.render(row)}
            </TableCell>)}
            {rowActions && <TableCell align="right"
              onClick={event => event.stopPropagation()} sx={{ py: 0.25 }}>
              {rowActions(row)}
            </TableCell>}
          </TableRow>)}
        </TableBody>
      </Table>
      {!loading && !error && rows.length === 0 &&
        <EmptyState title={emptyTitle} description={emptyDescription} action={emptyAction} />}
      {loading && rows.length === 0 && <LoadingState />}
    </TableContainer>
    {error && <ErrorState message={error} onRetry={onRetry} />}
    {footer && <Box sx={{ borderTop: 1, borderColor: "divider", px: 2, py: 1 }}>
      {footer}
    </Box>}
  </Box>;
}
