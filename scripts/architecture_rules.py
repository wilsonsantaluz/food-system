"""Configuration of the architecture checker (docs/architecture/DEPENDENCY-RULES.md).

Kept separate from the engine so that a reviewer can see every exception and
every rule mode in one place. Additions to ALLOWED_CROSS_FEATURE need a reason.
"""

# "ratchet": legacy debt tolerated, count may not grow. Switch to "enforce" at zero.
RULE_MODES = {
    "R1": "enforce",
    "R2": "ratchet",
    "R3": "ratchet",
    "R4": "ratchet",
    "R5": "enforce",
    "R6": "enforce",
    "R7": "ratchet",
    "R8": "ratchet",
    "R9": "report",
    "R10": "report",
    "R11": "enforce",
    "R12": "enforce",
    "AGG": "enforce",
}

RINGS = ("domain", "application", "infrastructure", "api", "desktop")

# Ring direction (DEPENDENCY-RULES §1). api -> infrastructure is allowed only
# in registration points.
RING_ALLOWED = {
    "domain": {"domain"},
    "application": {"domain", "application"},
    "infrastructure": {"domain", "application", "infrastructure"},
    "api": {"domain", "application", "api"},
    "desktop": {"desktop"},
}

# Third-party libraries per ring (DEPENDENCY-RULES §3).
FORBIDDEN_LIBRARIES = {
    "domain": r"FireDAC|Horse|Dext|RhemaVCL|Vcl\.|Winapi\.|Trysil|Data\.DB",
    "application": r"FireDAC|Horse|Dext|RhemaVCL|Vcl\.|Winapi\.|Trysil|Data\.DB",
    "infrastructure": r"Vcl\.|Dext|RhemaVCL|Horse",
    "api": r"FireDAC|Dext|Trysil|Vcl\.",
    "desktop": r"Dext|Horse|FireDAC|Trysil|Data\.DB",
}

# ADR-0028: pastas por tipo dentro do anel, agrupadas por contexto de negócio.
KIND_FOLDERS = {
    "domain": ("entities", "repositories"),
    "application": ("services", "usecases"),
    "infrastructure": ("repositories",),
}

# Shared (non-feature) second segments. Everything else is a feature.
CORE_SEGMENTS = {"core", "shell", "modules"}

# Feature vocabulary: unit segment -> feature, and the entity words a feature
# owns (used to detect aggregators and entity names inside Core).
FEATURE_ALIASES = {
    "organization": "organization",
    "identity": "identity",
    "users": "users",
    "roles": "roles",
    "audit": "audit",
    "people": "people",
    "customers": "people",   # Desktop.Customers é a tela do contexto Pessoas
    "catalog": "catalog",
    "floor": "floor",
    "orders": "orders",
    "cash": "cash",
    "production": "production",
    "printing": "printing",
    "stock": "stock",
    "fiscal": "fiscal",
    "selfservice": "selfservice",
    "publicpanel": "publicpanel",
    "reports": "reports",
    "operations": "operations",
}
FEATURE_ENTITIES = {
    "people": r"Customer|Supplier",
    "orders": r"Order(?!By)",
    "cash": r"Cash",
    "stock": r"Stock",
    "fiscal": r"Fiscal",
}

# DEPENDENCY-RULES §4. (from feature, to feature): reason.
ALLOWED_CROSS_FEATURE = {
    (f, "identity"): "authorization identity"
    for f in FEATURE_ALIASES.values() if f != "identity"
}
ALLOWED_CROSS_FEATURE[("identity", "users")] = "login verifies a user account"
ALLOWED_CROSS_FEATURE[("orders", "floor")] = "a comanda pertence a um cartao-comanda e a uma mesa do salao"
ALLOWED_CROSS_FEATURE[("organization", "migrations")] = "o assistente inicial carrega a migracao de exemplo (dados de demonstracao)"
ALLOWED_CROSS_FEATURE[("selfservice", "floor")] = "o tablet confere o codigo do cartao-comanda cadastrado no salao"

# Registration points may reference every feature and, in the API ring,
# infrastructure. Matched against the lower-case unit name or file name.
REGISTRATION_POINTS = (
    r"rhemalicefood\.api\.server",            # .dpr composition root
    r"rhemalicefood\.desktop",                # Blueprint.Desktop.dpr (program name)
    r"rhemalicefood\.api\.modules",
    r"rhemalicefood\.api\.[a-z]+\.module",
    r"rhemalicefood\.desktop\.modules",
    # Os frames são inline no Main.dfm (criá-los em execução falha na VCL): o Shell os registra.
    r"rhemalicefood\.desktop\.shell\.(main|login)",
    r"rhemalicefood\.desktop\.[a-z]+\.module",
)

AGGREGATE_UNITS = {
    "rhemalicefood.application.services.records",
    "rhemalicefood.desktop.crud",
}

# Size warnings (R10).
MAX_UNIT_LINES = 400
MAX_PUBLIC_METHODS = 15
