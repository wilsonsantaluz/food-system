import { Navigate, Route, Routes } from "react-router-dom";
import type { Theme } from "../../shared/theme/preference";
import { useOperationsAuth } from "./AuthContext";
import { AccessDeniedPage, OperationsShell } from "./OperationsShell";
import { LoginPage } from "./LoginPage";
import { ModulePage } from "./ModulePage";
import { PdvPage } from "./pdv/PdvPage";
import { KdsPage } from "./kds/KdsPage";
import { PublicPanelPage } from "./PublicPanelPage";
import { SalonPage } from "./salon/SalonPage";
import { TrackingPage } from "./TrackingPage";
import { canAccess, operationalModules } from "./moduleAccess";
import type { OperationalModule } from "./moduleAccess";

function ProtectedModule({ module, theme, onToggleTheme }: {
  module: OperationalModule;
  theme: Theme;
  onToggleTheme: () => void;
}) {
  const auth = useOperationsAuth();
  if (auth.status !== "ready" || !auth.contexts) {
    return <LoginPage theme={theme} onToggleTheme={onToggleTheme} />;
  }
  if (!canAccess(module, auth.contexts.permissions)) {
    return <AccessDeniedPage module={module} theme={theme} onToggleTheme={onToggleTheme} />;
  }
  if (module.id === "pdv") return <PdvPage module={module} theme={theme} onToggleTheme={onToggleTheme} />;
  if (module.id === "pedidos") return <SalonPage module={module} theme={theme} onToggleTheme={onToggleTheme} />;
  if (module.id === "cozinha") return <KdsPage module={module} theme={theme} onToggleTheme={onToggleTheme} />;
  return <OperationsShell module={module} theme={theme} onToggleTheme={onToggleTheme}>
    <ModulePage module={module} />
  </OperationsShell>;
}

export function OperationsRoutes({ theme, onToggleTheme }: {
  theme: Theme;
  onToggleTheme: () => void;
}) {
  const [pdv, pedidos, cozinha] = operationalModules;
  return <Routes>
    <Route path="/pdv" element={<ProtectedModule module={pdv} theme={theme} onToggleTheme={onToggleTheme} />} />
    <Route path="/pedidos" element={<ProtectedModule module={pedidos} theme={theme} onToggleTheme={onToggleTheme} />} />
    <Route path="/cozinha" element={<ProtectedModule module={cozinha} theme={theme} onToggleTheme={onToggleTheme} />} />
    <Route path="/painel" element={<PublicPanelPage theme={theme} onToggleTheme={onToggleTheme} />} />
    <Route path="/rastreio" element={<TrackingPage theme={theme} onToggleTheme={onToggleTheme} />} />
    <Route path="*" element={<Navigate to="/pdv" replace />} />
  </Routes>;
}
