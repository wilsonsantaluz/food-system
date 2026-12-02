"""Instrumentação de tempos para a validação por perfis (scripts/validate.py).

Cada suíte emite linhas "[[TIMING]] {json}" no stdout. O runner coleta os tempos por fase
(preparação do banco/migrações, inicialização do servidor) e mede o tempo total da suíte.
Também funciona quando a suíte é executada manualmente: as linhas aparecem junto da saída normal.
"""
import json
import os
from pathlib import Path
import sys
import time

TAG = "[[TIMING]] "
_ACTIVE = os.environ.get("RHEMALICE_FOOD_VALIDATION_SUITE") or Path(sys.argv[0]).name


def suite_name() -> str:
    return _ACTIVE


def emit(phase: str, seconds: float, **extra) -> None:
    payload = {"phase": phase, "seconds": round(seconds, 3), "suite": suite_name()}
    payload.update(extra)
    print(TAG + json.dumps(payload, ensure_ascii=False), flush=True)


class Timer:
    """Contexto simples: with Timer("server_startup") as t: ...; t.seconds."""
    def __init__(self, phase: str, **extra):
        self.phase = phase
        self.extra = extra
        self.seconds = 0.0
        self._start = 0.0

    def __enter__(self):
        self._start = time.perf_counter()
        return self

    def __exit__(self, exc_type, exc, tb):
        self.seconds = time.perf_counter() - self._start
        emit(self.phase, self.seconds, **self.extra)
        return False
