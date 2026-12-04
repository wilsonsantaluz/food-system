import { StrictMode, Suspense, lazy } from "react";
import { createRoot } from "react-dom/client";
import { Navigate, RouterProvider, createBrowserRouter, useLocation } from "react-router-dom";
import { LoadingScreen } from "./shared/components/LoadingScreen";

// Cada app é um pacote separado: o tablet não baixa o administrativo e vice-versa.
const AdminApp = lazy(() => import("./apps/admin"));
const OperationsApp = lazy(() => import("./apps/operations"));
const TabletApp = lazy(() => import("./apps/tablet"));

const rootElement = document.getElementById("root");

if (!rootElement) {
  throw new Error("Elemento raiz do aplicativo nao encontrado.");
}

// A raiz continua abrindo o administrativo (inclusive "/#laboratorio").
function RootRedirect() {
  const { hash, search } = useLocation();
  return <Navigate to={{ pathname: "/admin", hash, search }} replace />;
}

const router = createBrowserRouter([
  { path: "/", element: <RootRedirect /> },
  { path: "/admin/*", element: <Suspense fallback={<LoadingScreen />}><AdminApp /></Suspense> },
  { path: "/tablet/*", element: <Suspense fallback={<LoadingScreen />}><TabletApp /></Suspense> },
  // O app operacional é um único pacote para preservar a sessão ao navegar entre módulos.
  { path: "*", element: <Suspense fallback={<LoadingScreen />}><OperationsApp /></Suspense> },
]);

createRoot(rootElement).render(
  <StrictMode>
    <RouterProvider router={router} />
  </StrictMode>,
);
