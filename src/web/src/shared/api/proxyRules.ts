// Regras do proxy de desenvolvimento/preview do Vite (vite.config.ts). Produção não usa o Vite.
// Administrativo web: só consultas, login e logout, sem repassar cookies.
// Autoatendimento (/v1/tablet/): todos os métodos e o cookie HttpOnly do terminal; a autorização
// continua inteira no backend (credencial, anti-CSRF e escopo do terminal).

export const isTabletPath = (path: string): boolean => path.startsWith("/v1/tablet/");

export function proxyAllows(method: string, path: string): boolean {
  return method === "GET" || isTabletPath(path) || (path === "/v1/sessions" && method === "POST") ||
    (path === "/v1/sessions/current" && method === "DELETE");
}

/** Cookies só seguem para as rotas do tablet (credencial do terminal). */
export const proxyKeepsCookie = (path: string): boolean => isTabletPath(path);
