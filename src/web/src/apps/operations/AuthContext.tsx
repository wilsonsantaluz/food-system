import { useQueryClient } from "@tanstack/react-query";
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import type { ReactNode } from "react";
import { ApiError } from "../../shared/api/client";
import type { Api, CompanyContext, Contexts, NamedRef } from "../../shared/api/client";

type AuthStatus = "signedOut" | "signingIn" | "ready";

type SelectedEstablishment = { company: CompanyContext; unit: NamedRef };

type AuthValue = {
  api: Api;
  status: AuthStatus;
  token: string | null;
  contexts: Contexts | null;
  establishmentId: string;
  setEstablishmentId: (id: string) => void;
  selected: SelectedEstablishment | null;
  establishments: SelectedEstablishment[];
  error: string;
  signIn: (login: string, password: string) => Promise<void>;
  signOut: () => Promise<void>;
  expire: (message?: string) => void;
};

const AuthContext = createContext<AuthValue | null>(null);

/** Sessão do operador. O token fica somente nesta árvore React, nunca em storage. */
export function OperationsAuthProvider({ api, children, allowEmpty = false }: {
  api: Api; children: ReactNode;
  /** Implantação: o administrador da instalação entra mesmo sem empresa/filial cadastrada. */
  allowEmpty?: boolean;
}) {
  const queryClient = useQueryClient();
  const [status, setStatus] = useState<AuthStatus>("signedOut");
  const [token, setToken] = useState<string | null>(null);
  const [contexts, setContexts] = useState<Contexts | null>(null);
  const [establishmentId, setEstablishmentIdState] = useState("");
  const [error, setError] = useState("");

  const establishments = useMemo<SelectedEstablishment[]>(() => contexts?.companies.flatMap(company =>
    company.establishments.map(unit => ({ company, unit }))) ?? [], [contexts]);
  const selected = establishments.find(item => item.unit.id === establishmentId) ?? null;

  const setEstablishmentId = useCallback((id: string) => {
    setEstablishmentIdState(current => establishments.some(item => item.unit.id === id) ? id : current);
  }, [establishments]);

  // Abre a sessão a partir de um token já emitido (login por senha ou entrega do Desktop).
  const openSession = useCallback(async (session: { token: string }) => {
    const loaded = await api.contexts(session.token);
    const first = loaded.companies.flatMap(company =>
      company.establishments.map(unit => ({ company, unit })))[0];
    if (!first && allowEmpty && loaded.installation) {
      setToken(session.token);
      setContexts(loaded);
      setEstablishmentIdState("");
      setStatus("ready");
      return;
    }
    if (!first) {
      try { await api.signOut(session.token); } catch { /* token local descartado */ }
      setStatus("signedOut");
      setError("Seu usuário não tem estabelecimento acessível.");
      return;
    }
    setToken(session.token);
    setContexts(loaded);
    setEstablishmentIdState(first.unit.id);
    setStatus("ready");
  }, [api, allowEmpty]);

  const failSignIn = useCallback((failure: unknown) => {
    setStatus("signedOut");
    setToken(null);
    setContexts(null);
    setEstablishmentIdState("");
    setError(failure instanceof ApiError ? failure.message
      : failure instanceof Error ? failure.message : "Falha inesperada ao entrar.");
  }, []);

  const signIn = useCallback(async (login: string, password: string) => {
    setStatus("signingIn");
    setError("");
    try {
      await openSession(await api.signIn(login, password));
    } catch (failure) {
      failSignIn(failure);
    }
  }, [api, openSession, failSignIn]);

  // Entrada vinda do Desktop: o endereço traz #handoff=<código de uso único>. O código fica no
  // fragmento (não vai ao servidor nem a logs) e é removido da barra antes de ser trocado.
  const handoffStarted = useRef(false);
  useEffect(() => {
    if (handoffStarted.current) return;
    const match = /^#handoff=([0-9a-f]{64})$/.exec(window.location.hash);
    if (!match) return;
    handoffStarted.current = true;
    window.history.replaceState(null, "", window.location.pathname + window.location.search);
    setStatus("signingIn");
    setError("");
    api.redeemHandoff(match[1]).then(openSession).catch(failure => {
      failSignIn(failure instanceof ApiError && failure.status === 401
        ? new Error("O link do Desktop expirou ou já foi usado. Entre com usuário e senha.") : failure);
    });
  }, [api, openSession, failSignIn]);

  const signOut = useCallback(async () => {
    const current = token;
    setToken(null);
    setContexts(null);
    setEstablishmentIdState("");
    setStatus("signedOut");
    setError("");
    if (current) {
      try { await api.signOut(current); } catch { /* o token local já foi descartado */ }
    }
  }, [api, token]);

  const expire = useCallback((message = "Sessão expirada ou revogada. Entre novamente.") => {
    setToken(null);
    setContexts(null);
    setEstablishmentIdState("");
    setStatus("signedOut");
    setError(message);
    // Dados da sessão anterior não podem aparecer para o próximo operador.
    queryClient.clear();
  }, [queryClient]);

  // Sessão vencida (ociosa 30 min ou 8 h) ou revogada: qualquer consulta ou gravação que volte 401 leva
  // direto ao login, sem exigir que o operador force a saída. Ao voltar para a aba, as consultas
  // são refeitas e o 401 dispara o mesmo caminho.
  useEffect(() => {
    if (!token) return;
    const isUnauthorized = (error: unknown) => error instanceof ApiError && error.status === 401;
    const stopQueries = queryClient.getQueryCache().subscribe(event => {
      if (event.type === "updated" && event.action.type === "error" && isUnauthorized(event.action.error))
        expire("Sua sessão expirou. Entre novamente.");
    });
    const stopMutations = queryClient.getMutationCache().subscribe(event => {
      if (event.type === "updated" && event.action.type === "error" && isUnauthorized(event.action.error))
        expire("Sua sessão expirou. Entre novamente.");
    });
    return () => { stopQueries(); stopMutations(); };
  }, [queryClient, token, expire]);

  const value = useMemo<AuthValue>(() => ({
    api, status, token, contexts, establishmentId, setEstablishmentId, selected, establishments, error,
    signIn, signOut, expire,
  }), [api, status, token, contexts, establishmentId, setEstablishmentId, selected, establishments, error,
    signIn, signOut, expire]);

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useOperationsAuth(): AuthValue {
  const value = useContext(AuthContext);
  if (!value) throw new Error("useOperationsAuth exige OperationsAuthProvider.");
  return value;
}
