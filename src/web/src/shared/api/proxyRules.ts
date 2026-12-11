// Regras do proxy de desenvolvimento/preview do Vite (vite.config.ts). Produção não usa o Vite:
// o React é servido pelo próprio servidor Horse. A autorização definitiva está sempre na API.
// - Administrativo web (console): consultas e escritas nos recursos cadastrais; sem cookies.
// - Operacional autenticado: escritas apenas nos prefixos de comandas, caixa e chamados.
// - Autoatendimento (/v1/tablet/): todos os métodos e o cookie HttpOnly do terminal.
// Escritas fora das listas abaixo continuam bloqueadas no proxy.

export const isTabletPath = (path: string): boolean => path.startsWith("/v1/tablet/");
export const isPublicPath = (path: string): boolean => path.startsWith("/v1/public/");
const publicWrites = new Set(["/v1/public/panel/pairing", "/v1/public/tracking/session"]);

const uuid = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}";
const operationalWrites = new RegExp(
  `^/v1/establishments/${uuid}/(orders|cash-sessions|service-requests|production)(/|$)`);

// Recursos consumidos pelo console administrativo (React), separados por escopo. Ao implementar
// uma nova tela de escrita, inclua a rota aqui; a API continua sendo a autoridade de autorização.
const companyWriteSegments = new Set([
  "products", "categories", "units", "option-groups", "option-group-items", "product-option-groups",
  "customers",
  "customer-addresses", "suppliers", "payment-methods",
  "financial-categories", "card-fee-rules", "staff-roles", "staff-assignments",
]);
const establishmentWriteSegments = new Set([
  "prices", "menus", "menu-items", "product-availability", "rooms", "tables", "tab-cards", "tab-card-batches",
  "production-sectors",
  "stock-warehouses", "stock-policies", "stock-conversions", "stock-recipes",
  "stock-recipe-lines", "stock", "payables", "receivables", "delivery-zones", "table-terminals", "tablet-settings",
]);
const adminWriteRoute = new RegExp(
  `^/v1/(companies|establishments)/${uuid}/([a-z-]+)(/|$)`);

function adminWriteAllowed(path: string): boolean {
  const match = adminWriteRoute.exec(path);
  if (match === null) return false;
  return (match[1] === "companies" ? companyWriteSegments : establishmentWriteSegments)
    .has(match[2]);
}

function isSafePath(clean: string): boolean {
  return !(clean.includes("..") || clean.includes("\\") || clean.includes("//") ||
    /%(2e|2f|5c)/i.test(clean));
}

// Rotas administrativas fora do catálogo declarativo (empresas, filiais, usuários, perfis).
// A API valida permissão e escopo; o proxy só libera o caminho de desenvolvimento.
const consoleCreates: RegExp[] = [
  /^\/v1\/(companies|establishments|economic-groups)$/,
  /^\/v1\/installation\/demo-data$/,
  /^\/v1\/users$/,
  /^\/v1\/users\/invite$/,
  /^\/v1\/roles$/,
  /^\/v1\/role-bindings$/,
];
// Criação e alteração compartilham estas rotas com identificador.
const consoleMutations: RegExp[] = [
  new RegExp(`^/v1/(companies|establishments|economic-groups)/${uuid}$`),
  new RegExp(`^/v1/users/${uuid}$`),
  new RegExp(`^/v1/users/${uuid}/(password|pin)$`),
  new RegExp(`^/v1/roles/${uuid}$`),
  new RegExp(`^/v1/role-bindings/${uuid}$`),
];

function consoleWriteAllowed(clean: string): boolean {
  return consoleMutations.some(pattern => pattern.test(clean)) ||
    consoleCreates.some(pattern => pattern.test(clean));
}

function consoleMutationAllowed(clean: string): boolean {
  return consoleMutations.some(pattern => pattern.test(clean));
}

// Recebimento do fiado: só o POST de criação.
const customerReceipts = new RegExp(`^/v1/establishments/${uuid}/customers/${uuid}/receipts$`);

/** Escrita permitida no proxy: o restante da autorização é da API. */
export function proxyAllowsWrite(path: string): boolean {
  const clean = path.split("?")[0];
  if (!isSafePath(clean)) return false;
  return operationalWrites.test(clean) || customerReceipts.test(clean) || adminWriteAllowed(clean) ||
    consoleWriteAllowed(clean);
}

export function proxyAllows(method: string, path: string): boolean {
  const clean = path.split("?")[0];
  if (method === "GET" || isTabletPath(clean)) return true;
  if (clean === "/v1/sessions" && method === "POST") return true;
  if (clean === "/v1/sessions/current" && method === "DELETE") return true;
  if (publicWrites.has(clean) && method === "POST") return true;
  if (clean === "/v1/public/tracking/session" && method === "DELETE") return true;
  if (method === "POST") return proxyAllowsWrite(clean);
  if (method === "PUT" || method === "DELETE") {
    return isSafePath(clean) &&
      (adminWriteAllowed(clean) || consoleMutationAllowed(clean));
  }
  return false;
}

/** Cookies só seguem para as rotas do tablet (credencial do terminal). */
export const proxyKeepsCookie = (path: string): boolean => isTabletPath(path) || isPublicPath(path);
