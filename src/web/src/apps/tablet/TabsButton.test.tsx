import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { ThemeProvider } from "@mui/material/styles";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { CartProvider } from "../../features/cart/CartContext";
import { createCartApi, tabsQueryKey } from "../../features/cart/api";
import type { TableTabs } from "../../features/cart/api";
import { createAppTheme } from "../../shared/theme/muiTheme";
import { TabsButton } from "./TabsButton";

const A = "11111111-1111-4111-8111-111111111111";
const B = "22222222-2222-4222-8222-222222222222";

function render(tabs?: TableTabs) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  if (tabs) client.setQueryData(tabsQueryKey, tabs);
  return renderToStaticMarkup(
    <QueryClientProvider client={client}>
      <ThemeProvider theme={createAppTheme("light")}>
        <CartProvider api={createCartApi(async () => new Response("{}"))} enabled={false} onDenied={() => {}}>
          <TabsButton switchTable={async () => undefined} />
        </CartProvider>
      </ThemeProvider>
    </QueryClientProvider>);
}

describe("botão de comandas do tablet", () => {
  it("shows the comanda in use and how to switch", () => {
    const markup = render({ self_open: true, data: [
      { attendance_id: A, order_number: 7, name: null, current: true },
      { attendance_id: B, order_number: 8, name: "Ana", current: false }] });
    expect(markup).toContain("Comanda 7");
    expect(markup).toContain("Trocar de comanda");
    // O diálogo só abre ao tocar; fechado, nada de PIN nem de troca de mesa.
    expect(markup).not.toContain("Comandas desta mesa");
    expect(markup).not.toContain("PIN do garçom");
  });

  it("uses the name of a named comanda", () => {
    const markup = render({ self_open: false, data: [
      { attendance_id: B, order_number: 8, name: "Ana", current: true }] });
    expect(markup).toContain("Ana");
    expect(markup).not.toContain("Comanda 8");
  });

  it("renders nothing before the comandas are known or without a current one", () => {
    expect(render()).not.toContain("Trocar de comanda");
    expect(render({ self_open: true, data: [{ attendance_id: A, order_number: 7, name: null, current: false }] }))
      .not.toContain("Trocar de comanda");
  });
});
