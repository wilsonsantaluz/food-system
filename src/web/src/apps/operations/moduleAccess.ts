// Módulos operacionais e suas permissões mínimas. O servidor continua sendo a autoridade;
// esta lista decide apenas o que o shell mostra e quais rotas podem ser abertas.
export type ModuleId = "pdv" | "pedidos" | "cozinha";

export type OperationalModule = {
  id: ModuleId;
  path: `/${ModuleId}`;
  label: string;
  title: string;
  description: string;
  requiredPermissions: readonly string[];
  /** Provisório até a Fase D criar production.read. */
  provisional?: boolean;
};

export const operationalModules: readonly OperationalModule[] = [
  {
    id: "pdv",
    path: "/pdv",
    label: "PDV",
    title: "Ponto de venda",
    description: "Venda rápida de balcão com comanda, caixa e recebimento.",
    requiredPermissions: ["orders.read", "orders.write", "orders.close", "payments.write", "cash.operate",
      "menus.read", "catalog.read", "payment_methods.read"],
  },
  {
    id: "pedidos",
    path: "/pedidos",
    label: "Pedidos",
    title: "Pedidos e salão",
    description: "Comandas abertas, mesas, chamados e acompanhamento do atendimento.",
    requiredPermissions: ["orders.read"],
  },
  {
    id: "cozinha",
    path: "/cozinha",
    label: "Cozinha",
    title: "Produção",
    description: "Acompanhamento do preparo por estação, sem valores financeiros.",
    // Provisório: a permissão production.read nasce com o domínio de produção na Fase D.
    requiredPermissions: ["orders.read"],
    provisional: true,
  },
] as const;

export function canAccess(module: OperationalModule, permissions: readonly string[]): boolean {
  return module.requiredPermissions.every(permission => permissions.includes(permission));
}

export function visibleModules(permissions: readonly string[]): OperationalModule[] {
  return operationalModules.filter(module => canAccess(module, permissions));
}

export function moduleForPath(pathname: string): OperationalModule | undefined {
  return operationalModules.find(module => pathname === module.path || pathname.startsWith(`${module.path}/`));
}

export function firstAllowedPath(permissions: readonly string[]): string {
  return visibleModules(permissions)[0]?.path ?? "/pdv";
}
