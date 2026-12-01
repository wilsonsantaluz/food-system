import { useMemo } from "react";
import { useLocation } from "react-router-dom";
import { apiBaseUrl, createApi } from "../../shared/api/client";
import { Laboratory } from "./Laboratory";
import { OperationalApp } from "./operational";
import "./styles.css";

/** Área administrativa web (/admin). "#laboratorio" mantém o laboratório visual separado. */
export default function AdminApp() {
  const { hash } = useLocation();
  const api = useMemo(() => createApi(window.fetch.bind(window), apiBaseUrl(import.meta.env.VITE_API_BASE_URL)), []);
  return hash === "#laboratorio" ? <Laboratory /> : <OperationalApp api={api} />;
}
