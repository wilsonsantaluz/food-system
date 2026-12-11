import { StrictMode, Suspense, lazy } from "react";
import { createRoot } from "react-dom/client";
import { RouterProvider, createBrowserRouter } from "react-router-dom";
import { LoadingScreen } from "./shared/components/LoadingScreen";
import { PortalPage } from "./apps/portal/PortalPage";

// Cada app é um pacote separado: o tablet não baixa o administrativo e vice-versa.
const AdminApp = lazy(() => import("./apps/admin"));
const OperationsApp = lazy(() => import("./apps/operations"));
const SetupWizardApp = lazy(() => import("./apps/implantacao"));
const TabletApp = lazy(() => import("./apps/tablet"));
const SimulatorPage = lazy(() => import("./apps/payments/SimulatorPage"));

const rootElement = document.getElementById("root");

if (!rootElement) {
  throw new Error("Elemento raiz do aplicativo nao encontrado.");
}

const router = createBrowserRouter([
  { path: "/", element: <PortalPage /> },
  { path: "/admin/*", element: <Suspense fallback={<LoadingScreen />}><AdminApp /></Suspense> },
  { path: "/implantacao/*", element: <Suspense fallback={<LoadingScreen />}><SetupWizardApp /></Suspense> },
  { path: "/tablet/*", element: <Suspense fallback={<LoadingScreen />}><TabletApp /></Suspense> },
  { path: "/maquininha/:key", element: <Suspense fallback={<LoadingScreen />}><SimulatorPage /></Suspense> },
  // O app operacional é um único pacote para preservar a sessão ao navegar entre módulos.
  { path: "*", element: <Suspense fallback={<LoadingScreen />}><OperationsApp /></Suspense> },
]);

createRoot(rootElement).render(
  <StrictMode>
    <RouterProvider router={router} />
  </StrictMode>,
);
