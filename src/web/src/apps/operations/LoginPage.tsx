import { useState } from "react";
import type { FormEvent } from "react";
import { Alert, Box, Button, Paper, Stack, TextField, Typography } from "@mui/material";
import { useLocation } from "react-router-dom";
import { moduleForPath } from "./moduleAccess";
import { useOperationsAuth } from "./AuthContext";

/** Entrada do operador. Sem cadastro e sem credencial persistida. */
export function LoginPage() {
  const { status, error, signIn } = useOperationsAuth();
  const location = useLocation();
  const module = moduleForPath(location.pathname);
  const [login, setLogin] = useState("");
  const [password, setPassword] = useState("");
  const busy = status === "signingIn";

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const user = login.trim();
    if (!user || !password || busy) return;
    setPassword("");
    void signIn(user, password);
  }

  return <Box sx={{ minHeight: "100vh", display: "grid", placeItems: "center", px: 2, py: 4 }}>
    <Paper component="form" onSubmit={submit} elevation={0}
      sx={{ width: "100%", maxWidth: 440, p: { xs: 2.5, sm: 4 }, border: 1, borderColor: "divider" }}>
      <Stack spacing={2}>
        <Box>
          <Typography variant="h1" sx={{ fontSize: { xs: 24, sm: 28 }, color: "primary.main" }}>
            RhemAlice-Food
          </Typography>
          <Typography variant="h2" sx={{ fontSize: 20, mt: 0.5 }}>
            Entrar{module ? ` no ${module.label}` : ""}
          </Typography>
          <Typography color="text.secondary" sx={{ mt: 0.5 }}>
            Use o usuário criado no administrativo. A sessão fica somente nesta aba.
          </Typography>
        </Box>
        {error && <Alert severity="error" role="alert">{error}</Alert>}
        <TextField label="Usuário" value={login} onChange={event => setLogin(event.target.value)}
          autoComplete="username" autoFocus required inputProps={{ minLength: 3, maxLength: 80 }}
          disabled={busy} fullWidth />
        <TextField label="Senha" type="password" value={password}
          onChange={event => setPassword(event.target.value)} autoComplete="current-password"
          required inputProps={{ maxLength: 1024 }} disabled={busy} fullWidth />
        <Button type="submit" variant="contained" size="large" disabled={busy || !login.trim() || !password}
          sx={{ minHeight: 48 }}>
          {busy ? "Entrando..." : "Entrar"}
        </Button>
      </Stack>
    </Paper>
  </Box>;
}
