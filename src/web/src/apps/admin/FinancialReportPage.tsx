import { useState } from "react";
import {
  Box, Button, Stack, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, TextField,
  Typography,
} from "@mui/material";
import { useQuery } from "@tanstack/react-query";
import type { FinancialReport, ReportRow } from "../../shared/api/admin";
import { formatCents } from "../../shared/api/client";
import { adminApi } from "./adminApi";
import { ErrorState, LoadingState, PageHeader } from "../../shared/components/admin/primitives";
import { useOperationsAuth } from "../operations/AuthContext";

const months = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"];
const strong = new Set(["net", "operating", "before_tax", "result", "balance"]);

const sections: Array<{ title: string; rows: (report: FinancialReport) => ReportRow[] }> = [
  { title: "DRE simplificado", rows: report => report.dre },
  { title: "Fluxo de caixa", rows: report => report.flow },
  { title: "Despesas por categoria", rows: report => report.expenses },
  { title: "Outras receitas por categoria", rows: report => report.incomes },
  { title: "Vendas por forma de pagamento", rows: report => report.methods },
  { title: "Taxas de cartão e Pix", rows: report => report.fees },
];

/** Dinheiro com sinal; a margem vem em pontos-base. */
export function reportValue(row: ReportRow, value: number): string {
  if (row.key === "margin") return `${(value / 100).toFixed(1).replace(".", ",")}%`;
  return value < 0 ? `-${formatCents(-value)}` : formatCents(value);
}

/** CSV com ponto e vírgula e vírgula decimal, como o Excel em português abre. */
export function reportCsv(report: FinancialReport): string {
  const number = (value: number) => (value / 100).toFixed(2).replace(".", ",");
  const text = (value: string) => `"${value.replace(/"/g, '""')}"`;
  const lines: string[] = [];
  for (const section of sections) {
    lines.push([text(section.title), ...months, "Total"].join(";"));
    for (const row of section.rows(report)) {
      lines.push([text(row.name ?? ""), ...row.months.map(number), number(row.total_cents)].join(";"));
    }
    lines.push("");
  }
  return "﻿" + lines.join("\r\n");
}

function download(report: FinancialReport) {
  const url = URL.createObjectURL(new Blob([reportCsv(report)], { type: "text/csv;charset=utf-8" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = `financeiro-${report.year}.csv`;
  link.click();
  URL.revokeObjectURL(url);
}

function Section({ title, rows }: { title: string; rows: ReportRow[] }) {
  return <Box sx={{ border: 1, borderColor: "divider", borderRadius: 2, backgroundColor: "background.paper" }}>
    <Typography component="h2" sx={{ px: 2, pt: 1.5, fontWeight: 600 }}>{title}</Typography>
    {rows.length === 0
      ? <Typography sx={{ px: 2, py: 1.5, color: "text.secondary" }}>Sem lançamentos neste ano.</Typography>
      : <TableContainer>
        <Table size="small" aria-label={title}>
          <TableHead><TableRow>
            <TableCell sx={{ minWidth: 220 }} />
            {months.map(month => <TableCell key={month} align="right">{month}</TableCell>)}
            <TableCell align="right">Total</TableCell>
          </TableRow></TableHead>
          <TableBody>
            {rows.map(row => <TableRow key={row.key} hover
              sx={{ "& td, & th": { whiteSpace: "nowrap", fontWeight: strong.has(row.key) ? 700 : 400 } }}>
              <TableCell component="th" scope="row">{row.name}</TableCell>
              {row.months.map((value, index) =>
                <TableCell key={index} align="right">{reportValue(row, value)}</TableCell>)}
              <TableCell align="right">{reportValue(row, row.total_cents)}</TableCell>
            </TableRow>)}
          </TableBody>
        </Table>
      </TableContainer>}
  </Box>;
}

/** Resultado do ano da filial, mês a mês, com exportação para planilha. */
export function FinancialReportPage() {
  const auth = useOperationsAuth();
  const token = auth.token ?? "";
  const establishmentId = auth.establishmentId;
  const current = new Date().getFullYear();
  const [year, setYear] = useState(current);
  const report = useQuery({
    queryKey: ["admin-financial-report", establishmentId, year],
    queryFn: () => adminApi.financialReport(token, establishmentId, year),
    enabled: Boolean(token && establishmentId),
  });

  return <Stack spacing={1.5} sx={{ flex: 1, minHeight: 0, overflow: "auto" }}>
    <PageHeader title="Resultado (DRE)" description="Resultado e fluxo do ano na filial, mês a mês."
      actions={<Stack direction="row" spacing={1.5} alignItems="center">
        <TextField select size="small" label="Ano" value={year}
          slotProps={{ select: { native: true } }}
          onChange={event => setYear(Number(event.target.value))}>
          {Array.from({ length: 6 }, (_, index) => current - index).map(item =>
            <option key={item} value={item}>{item}</option>)}
        </TextField>
        <Button variant="outlined" disabled={!report.data}
          onClick={() => report.data && download(report.data)}>Exportar planilha</Button>
      </Stack>} />
    <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
      Despesas pelo mês de competência das contas a pagar. O custo da mercadoria entra pelas compras
      lançadas, não pelo estoque. Taxas e depósitos de cartão contam a partir da implantação das
      contas a receber.
    </Typography>
    {report.isLoading ? <LoadingState rows={6} />
      : !report.data ? <ErrorState message="Não foi possível carregar o relatório."
        onRetry={() => void report.refetch()} />
        : sections.map(section =>
          <Section key={section.title} title={section.title} rows={section.rows(report.data)} />)}
  </Stack>;
}
