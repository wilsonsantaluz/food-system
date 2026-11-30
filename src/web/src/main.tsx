import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { App } from "./App";
import { apiBaseUrl, createApi } from "./api";
import { OperationalApp } from "./operational";
import "./styles.css";

const rootElement = document.getElementById("root");

if (!rootElement) {
  throw new Error("Elemento raiz do aplicativo nao encontrado.");
}

// "#laboratorio" mantém o laboratório visual separado das telas operacionais.
const laboratory = window.location.hash === "#laboratorio";

createRoot(rootElement).render(
  <StrictMode>
    {laboratory ? <App /> : <OperationalApp api={createApi(window.fetch.bind(window), apiBaseUrl(import.meta.env.VITE_API_BASE_URL))} />}
  </StrictMode>,
);
