import { useMemo, useRef } from "react";
import type { ReactNode } from "react";
import { Box } from "@mui/material";
import {
  DataGrid as MuiDataGrid, GridToolbarColumnsButton, GridToolbarContainer,
  GridToolbarDensitySelector, GridToolbarFilterButton, GridToolbarQuickFilter,
} from "@mui/x-data-grid";
import type { GridColDef, GridRenderCellParams, GridRowSelectionModel,
  GridValidRowModel } from "@mui/x-data-grid";
import { ptBR } from "@mui/x-data-grid/locales";
import { SearchInput, EmptyState, ErrorState } from "./primitives";

export type Column<T> = {
  key: string;
  header: string;
  render: (row: T) => ReactNode;
  align?: "left" | "right" | "center";
  width?: number;
  /** Largura mínima da coluna flexível (padrão 110). */
  minWidth?: number;
  sortable?: boolean;
  /** Valor textual usado para ordenar/filtrar quando `render` devolve componente. */
  value?: (row: T) => string | number | null;
};

export type SortState = { field: string; descending: boolean };

type DataGridProps<T extends GridValidRowModel> = {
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
  /** Conteúdo abaixo da grade (paginação controlada pelo servidor). */
  footer?: ReactNode;
  /** Altura mínima para a grade ocupar a área útil da página. */
  minHeight?: number;
  /** Busca textual controlada pelo servidor (25+ registros). */
  search?: { value: string; onChange: (value: string) => void; placeholder?: string };
  /** Controles extras exibidos na barra de ferramentas (ex.: filtro de situação). */
  toolbar?: ReactNode;
  /** Paginação/ordenação vêm do servidor: esconde filtros locais que só olhariam a página. */
  serverSide?: boolean;
  selection?: string[];
  onSelectionChange?: (ids: string[]) => void;
};

type GridToolbarSlotProps = {
  search?: DataGridProps<GridValidRowModel>["search"]; toolbar?: ReactNode; serverSide?: boolean;
};

/**
 * Componente de toolbar de identidade estável. Se o slot receber uma arrow function inline, o
 * DataGrid entende que o tipo mudou e remonta a barra a cada render — o que fazia o campo de
 * busca perder o foco a cada tecla. Os dados chegam pela referência da última renderização.
 */
function AdminGridToolbar({ search, toolbar, serverSide }: GridToolbarSlotProps
  & { [key: string]: unknown }) {
  return <GridToolbarContainer sx={{ gap: 1, px: 1.5, py: 1,
    borderBottom: 1, borderColor: "divider", flexWrap: "wrap" }}>
    {search && <Box sx={{ minWidth: 240, flex: { xs: 1, sm: "0 1 320px" } }}>
      <SearchInput value={search.value} onChange={search.onChange}
        placeholder={search.placeholder} />
    </Box>}
    {!search && !serverSide && <Box sx={{ minWidth: 200 }}>
      <GridToolbarQuickFilter debounceMs={200} />
    </Box>}
    {toolbar}
    <Box sx={{ flex: 1 }} />
    <GridToolbarColumnsButton />
    {!serverSide && <GridToolbarFilterButton />}
    <GridToolbarDensitySelector />
  </GridToolbarContainer>;
}

/**
 * Grade administrativa compartilhada sobre MUI X Data Grid Community. Entrega ordenação,
 * filtros, busca, redimensionamento/visibilidade de colunas, seleção, virtualização,
 * navegação por teclado e coluna de ações. A paginação/ordenação continua no servidor quando
 * `serverSide` está ativo; os demais cadastros usam a grade local.
 */
export function DataGrid<T extends GridValidRowModel>({
  columns, rows, getKey, loading, error, onRetry, emptyTitle = "Nenhum registro encontrado",
  emptyDescription, emptyAction, onRowClick, rowActions, sort, onSortChange, footer,
  minHeight = 280, search, toolbar, serverSide = false, selection, onSelectionChange,
}: DataGridProps<T>) {
  const gridColumns: GridColDef<T>[] = columns.map(column => ({
    field: column.key,
    headerName: column.header,
    width: column.width,
    flex: column.width ? undefined : 1,
    minWidth: column.width ?? column.minWidth ?? 110,
    align: column.align ?? "left",
    headerAlign: column.align ?? "left",
    sortable: column.sortable !== false && Boolean(onSortChange),
    valueGetter: (_value, row) => column.value ? column.value(row) : (row as Record<string, unknown>)[column.key] ?? "",
    renderCell: (params: GridRenderCellParams<T>) => <Box sx={{ display: "flex",
      alignItems: "center", minWidth: 0, width: "100%", justifyContent:
        column.align === "right" ? "flex-end" : column.align === "center" ? "center" : "flex-start" }}>
      {column.render(params.row)}
    </Box>,
  }));

  if (rowActions) {
    gridColumns.push({
      field: "__actions",
      headerName: "Ações",
      width: 148,
      minWidth: 148,
      sortable: false,
      filterable: false,
      disableColumnMenu: true,
      hideable: false,
      align: "right",
      headerAlign: "right",
      renderCell: (params: GridRenderCellParams<T>) => <Box
        onClick={event => event.stopPropagation()}
        sx={{ display: "flex", gap: 0.25, justifyContent: "flex-end", width: "100%" }}>
        {rowActions(params.row)}
      </Box>,
    });
  }

  const showFooter = footer !== undefined;

  // Slot estável: a mesma função em todos os renders, alimentada pela referência atualizada.
  const toolbarRef = useRef<GridToolbarSlotProps>({ search, toolbar, serverSide });
  toolbarRef.current = { search, toolbar, serverSide };
  const ToolbarSlot = useMemo(() => function StableGridToolbar() {
    return <AdminGridToolbar {...toolbarRef.current} />;
  }, []);

  return <Box sx={{ display: "flex", flexDirection: "column", flex: 1, minHeight: 0 }}>
    <Box sx={{ display: "flex", flexGrow: 1, minHeight, minWidth: 0 }}>
      <MuiDataGrid<T>
        rows={rows}
        columns={gridColumns}
        getRowId={row => getKey(row)}
        loading={loading}
        rowHeight={48}
        columnHeaderHeight={44}
        getRowClassName={params =>
          params.indexRelativeToCurrentPage % 2 === 0 ? "grid-row-even" : "grid-row-odd"}
        disableRowSelectionOnClick
        checkboxSelection={selection !== undefined}
        rowSelectionModel={selection
          ? { type: "include", ids: new Set<string>(selection) }
          : undefined}
        onRowSelectionModelChange={(model: GridRowSelectionModel) =>
          onSelectionChange?.([...model.ids].map(String))}
        sortModel={sort?.field ? [{ field: sort.field, sort: sort.descending ? "desc" : "asc" }] : []}
        onSortModelChange={model => {
          const next = model[0];
          onSortChange?.({ field: next?.field ?? "", descending: next?.sort === "desc" });
        }}
        onRowClick={onRowClick ? params => onRowClick(params.row) : undefined}
        pagination
        showToolbar
        localeText={ptBR.components.MuiDataGrid.defaultProps.localeText}
        initialState={{ pagination: { paginationModel: { page: 0, pageSize: 25 } } }}
        pageSizeOptions={[25, 50, 100]}
        hideFooter={showFooter || rows.length <= 25}
        slots={{
          toolbar: ToolbarSlot,
          noRowsOverlay: () => error
            ? <ErrorState message={error} onRetry={onRetry} />
            : <EmptyState title={emptyTitle} description={emptyDescription}
              action={emptyAction} />,
        }}
        sx={{
          flexGrow: 1,
          border: 0,
          borderRadius: 0,
          backgroundColor: "background.paper",
          // Sem linhas entre as linhas: o contraste vem do zebrado, mais limpo nos dois temas.
          "--DataGrid-rowBorderColor": "transparent",
          "& .MuiDataGrid-columnHeaders": {
            backgroundColor: theme => theme.palette.mode === "light"
              ? theme.palette.background.default : theme.palette.action.hover,
            borderBottomColor: "divider",
          },
          "& .MuiDataGrid-columnHeaderTitle": { fontWeight: 600, fontSize: 12,
            color: "text.secondary", textTransform: "uppercase", letterSpacing: "0.03em" },
          "& .MuiDataGrid-cell": { fontSize: 13.5, borderColor: "transparent",
            display: "flex", alignItems: "center", py: 1 },
          "& .grid-row-odd:not(:hover)": {
            backgroundColor: theme => theme.palette.mode === "light"
              ? "rgba(37, 49, 43, 0.025)" : "rgba(230, 233, 231, 0.04)",
          },
          "& .MuiDataGrid-row:hover": { backgroundColor: "action.hover" },
          "& .MuiDataGrid-cell:focus, & .MuiDataGrid-cell:focus-within":
            { outlineColor: "primary.main", outlineOffset: -1 },
          "& .MuiDataGrid-columnHeader:focus, & .MuiDataGrid-columnHeader:focus-within":
            { outline: "none" },
          "& .MuiDataGrid-toolbarContainer .MuiButton-root": { fontSize: 12.5 },
          "& .MuiDataGrid-footerContainer": { minHeight: 44, borderColor: "divider" },
        }}
      />
    </Box>
    {footer && <Box sx={{ borderTop: 1, borderColor: "divider", px: 1.5, py: 0.75 }}>
      {footer}
    </Box>}
  </Box>;
}
