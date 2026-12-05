// Instância única do cliente administrativo do console.
import { apiBaseUrl } from "../../shared/api/client";
import { createAdminApi } from "../../shared/api/admin";

export const adminApi = createAdminApi(window.fetch.bind(window),
  apiBaseUrl(import.meta.env.VITE_API_BASE_URL));
