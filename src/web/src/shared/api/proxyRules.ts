// Regras do proxy de desenvolvimento/preview do Vite (vite.config.ts). Produção não usa o Vite:
// o React é servido pelo próprio servidor Horse. A autorização definitiva está sempre na API.
// - Administrativo web: só consultas, login e logout, sem repassar cookies.
// - Operacional autenticado: escritas apenas nos prefixos de comandas, caixa e chamados.
// - Autoatendimento (/v1/tablet/): todos os métodos e o cookie HttpOnly do terminal.
// As escritas administrativas (cadastros, empresa, usuários) continuam bloqueadas no proxy.

export const isTabletPath = (path: string): boolean => path.startsWith("/v1/tablet/");
export const isPublicPath = (path: string): boolean => path.startsWith("/v1/public/");
const publicWrites = new Set(["/v1/public/panel/pairing", "/v1/public/tracking/session"]);

const uuid = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}";
const operationalWrites = new RegExp(
  `^/v1/establishments/${uuid}/(orders|cash-sessions|service-requests|production)(/|$)`);

/** Escrita operacional permitida no proxy: o restante da autorização é da API. */
export function proxyAllowsWrite(path: string): boolean {
  const clean = path.split("?")[0];
  if (clean.includes("..") || clean.includes("\\") || clean.includes("//") ||
      /%(2e|2f|5c)/i.test(clean)) return false;
  return operationalWrites.test(clean);
}

export function proxyAllows(method: string, path: string): boolean {
  const clean = path.split("?")[0];
  if (method === "GET" || isTabletPath(clean)) return true;
  if (clean === "/v1/sessions" && method === "POST") return true;
  if (clean === "/v1/sessions/current" && method === "DELETE") return true;
  if (publicWrites.has(clean) && method === "POST") return true;
  if (clean === "/v1/public/tracking/session" && method === "DELETE") return true;
  return method === "POST" && proxyAllowsWrite(clean);
}

/** Cookies só seguem para as rotas do tablet (credencial do terminal). */
export const proxyKeepsCookie = (path: string): boolean => isTabletPath(path) || isPublicPath(path);
