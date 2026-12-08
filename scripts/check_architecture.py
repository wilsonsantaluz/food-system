#!/usr/bin/env python3
"""Architecture conformance checker (docs/architecture/DEPENDENCY-RULES.md).

Builds the unit dependency graph of src/ from the `uses` clauses of every
.pas/.dpr file (comments and string literals stripped, compiler directives
kept) and evaluates rules R1-R12 plus the historical aggregate names. Each rule
is "enforce" (fails) or "report" (prints) according to architecture_rules.py.

Usage: check_architecture.py [--root DIR] [--strict] [--quiet]
  --strict  treat every rule as enforced (used by the final gate and fixtures)
  --quiet   print only the summary and enforced violations
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import architecture_rules as cfg  # noqa: E402


# --------------------------------------------------------------------------
# Pascal source model
# --------------------------------------------------------------------------

def strip_pascal(text: str) -> str:
    """Remove comments and string literals, keep {$...} directives and lines."""
    out: list[str] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and text.startswith("//", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif c == "{":
            j = text.find("}", i)
            j = n - 1 if j < 0 else j
            chunk = text[i:j + 1]
            out.append(chunk if chunk.startswith("{$") else "\n" * chunk.count("\n"))
            i = j + 1
        elif c == "(" and text.startswith("(*", i):
            j = text.find("*)", i)
            j = n - 2 if j < 0 else j
            out.append("\n" * text[i:j + 2].count("\n"))
            i = j + 2
        elif c == "'":
            j = i + 1
            while j < n:
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        j += 2
                        continue
                    break
                j += 1
            out.append("''")
            i = j + 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


HEADER = re.compile(r"(?im)^\s*(unit|program|library|package)\s+([\w.]+)\s*;")
USES = re.compile(r"(?is)\buses\b(.*?);")
SECTION = re.compile(r"(?im)^\s*implementation\b")
USES_ITEM = re.compile(r"^\s*([\w.]+)(?:\s+in\s+''.*)?\s*$", re.S)


@dataclass
class Unit:
    path: Path
    name: str
    kind: str
    ring: str | None
    text: str
    interface_uses: list[str] = field(default_factory=list)
    implementation_uses: list[str] = field(default_factory=list)

    @property
    def uses(self) -> list[str]:
        return self.interface_uses + self.implementation_uses

    @property
    def lname(self) -> str:
        return self.name.lower()


def parse_uses(block: str) -> list[str]:
    items = []
    for raw in block.split(","):
        raw = re.sub(r"\{\$[^}]*\}", "", raw)
        m = USES_ITEM.match(raw)
        if m:
            items.append(m.group(1))
    return items


def load_unit(path: Path, src: Path) -> Unit | None:
    raw = path.read_text(encoding="utf-8-sig", errors="replace")
    text = strip_pascal(raw)
    header = HEADER.search(text)
    if not header:
        return None
    parts = [p.lower() for p in path.relative_to(src).parts]
    ring = next((p for p in parts if p in cfg.RINGS), None)
    unit = Unit(path, header.group(2), header.group(1).lower(), ring, text)
    split = SECTION.search(text)
    head, tail = (text[:split.start()], text[split.start():]) if split else (text, "")
    m = USES.search(head)
    if m:
        unit.interface_uses = parse_uses(m.group(1))
    m = USES.search(tail)
    if m:
        unit.implementation_uses = parse_uses(m.group(1))
    return unit


# --------------------------------------------------------------------------
# Classification
# --------------------------------------------------------------------------

def ring_of(name: str) -> str | None:
    parts = name.lower().split(".")
    if len(parts) >= 2 and parts[0] == "rhemalicefood" and parts[1] in cfg.RINGS:
        return parts[1]
    return None


def feature_of(name: str) -> str | None:
    """Feature named by the third segment (Blueprint.<Ring>.<Feature>.*)."""
    parts = name.lower().split(".")
    if len(parts) < 3 or parts[0] != "rhemalicefood" or parts[1] not in cfg.RINGS:
        return None
    seg = parts[2]
    if seg in cfg.CORE_SEGMENTS:
        return None
    return cfg.FEATURE_ALIASES.get(seg, seg)


def is_core(name: str) -> bool:
    parts = name.lower().split(".")
    return len(parts) >= 3 and parts[2] in cfg.CORE_SEGMENTS


def is_registration_point(unit: Unit) -> bool:
    names = (unit.lname, unit.path.stem.lower())
    return any(re.fullmatch(p, n) for p in cfg.REGISTRATION_POINTS for n in names)


DECL = re.compile(r"\b[TIE][A-Z]\w*")


def entity_features(unit: Unit) -> set[str]:
    """Features whose entity vocabulary appears in declared type identifiers."""
    idents = set(DECL.findall(unit.text))
    found = set()
    for feature, pattern in cfg.FEATURE_ENTITIES.items():
        rx = re.compile(rf"^[TIE](?:{pattern})")
        if any(rx.match(i) for i in idents):
            found.add(feature)
    return found


# --------------------------------------------------------------------------
# Rules
# --------------------------------------------------------------------------

@dataclass
class Finding:
    rule: str
    path: str
    message: str


def rule_r1_r6(units: dict[str, Unit], rel) -> list[Finding]:
    out = []
    for u in units.values():
        if not u.ring:
            continue
        lib = re.compile(rf"^(?:{cfg.FORBIDDEN_LIBRARIES[u.ring]})", re.I)
        for dep in u.uses:
            if lib.match(dep):
                out.append(Finding("R6", rel(u), f"{u.ring} must not depend on {dep}"))
            target = ring_of(dep)
            if not target or target == u.ring:
                continue
            allowed = target in cfg.RING_ALLOWED[u.ring]
            if (u.ring == "api" and target == "infrastructure"
                    and is_registration_point(u)):
                allowed = True
            if not allowed:
                out.append(Finding("R1", rel(u), f"{u.ring} -> {target}: {dep}"))
    return out


def rule_r2(units, rel) -> list[Finding]:
    out = []
    for u in units.values():
        # A registration point (e.g. Blueprint.Desktop.Modules) names every
        # feature by design; it is not Core even though its segment is shared.
        if not is_core(u.name) or is_registration_point(u):
            continue
        for dep in u.uses:
            if feature_of(dep):
                out.append(Finding("R2", rel(u), f"Core references feature unit {dep}"))
        names = entity_features(u)
        if names:
            out.append(Finding("R2", rel(u),
                               f"Core declares entity-specific types ({', '.join(sorted(names))})"))
    return out


def rule_r3_r4(units, rel) -> list[Finding]:
    out = []
    for u in units.values():
        if not u.ring or is_registration_point(u):
            continue
        own = feature_of(u.name)
        referenced = {f for f in (feature_of(d) for d in u.uses) if f}
        declared = entity_features(u)
        features = referenced | declared | ({own} if own else set())
        # Allowed cross-feature links do not make a unit an aggregator.
        if own:
            features -= {t for (s, t) in cfg.ALLOWED_CROSS_FEATURE if s == own}
        if len(features) >= 2:
            out.append(Finding("R3", rel(u),
                               f"references/declares {len(features)} features: "
                               f"{', '.join(sorted(features))}"))
        if own:
            for dep in u.uses:
                target = feature_of(dep)
                if target and target != own and (own, target) not in cfg.ALLOWED_CROSS_FEATURE:
                    out.append(Finding("R4", rel(u), f"{own} -> {target}: {dep}"))
    return out


def rule_r5(units, rel, src: Path) -> list[Finding]:
    out = []
    for u in units.values():
        if u.kind != "unit" or not u.ring:
            continue
        parts = u.name.split(".")
        folder = [p.lower() for p in u.path.parent.relative_to(src).parts]
        ring = parts[1].lower()
        context = [parts[2].lower()] if len(parts) > 3 else []
        expected = [ring] + context
        # ADR-0028: contextos migrados ficam em <ring>/<tipo>/<Contexto> (api/controllers é plano).
        allowed = [expected] + [[ring, kind] + context for kind in cfg.KIND_FOLDERS.get(ring, ())]
        if ring == "api" and len(parts) == 4 and parts[3].lower() == "controller":
            allowed.append(["api", "controllers"])
        if folder not in allowed:
            out.append(Finding("R5", rel(u),
                               f"expected folder src/{'/'.join(expected)} for {u.name}"))
    return out


DCCREF = re.compile(r'<DCCReference\s+Include="([^"]+)"', re.I)


def rule_r7(units, rel, root: Path) -> list[Finding]:
    referenced = set()
    for proj in list(root.rglob("*.dproj")):
        if "build" in proj.relative_to(root).parts:
            continue
        for inc in DCCREF.findall(proj.read_text(encoding="utf-8-sig", errors="replace")):
            referenced.add((proj.parent / inc.replace("\\", "/")).resolve())
    out = []
    for u in units.values():
        if u.kind == "unit" and u.path.resolve() not in referenced:
            out.append(Finding("R7", rel(u), "unit is not a DCCReference of any .dproj"))
    return out


FRAME_DECL = re.compile(r"\b(\w+)\s*=\s*class\s*\(\s*(TFrame|TBlueprintFrame|TForm)\s*\)", re.I)


def rule_r8(units, rel) -> list[Finding]:
    out = []
    names = {u.lname for u in units.values()}
    for u in units.values():
        if u.ring != "desktop" or not FRAME_DECL.search(u.text):
            continue
        if re.search(r"\bvirtual\s*;\s*abstract\s*;", u.text):
            continue  # abstract base screen: no DFM or controller of its own
        if not u.path.with_suffix(".dfm").exists():
            out.append(Finding("R8", rel(u), "screen without a DFM"))
        if is_registration_point(u) or u.lname.endswith(".main"):
            continue
        feature = feature_of(u.name)
        # Either the screen's own controller (Shell.Login -> Shell.Login.Controller)
        # or a controller of the same feature.
        sibling = u.lname.removesuffix("frame").removesuffix("form") + "controller"
        has_controller = u.lname + ".controller" in names or sibling in names or any(
            n.endswith(".controller") and feature and feature_of(n) == feature
            for n in names)
        if not has_controller:
            out.append(Finding("R8", rel(u), "screen without a controller in its feature"))
    return out


FIELD_DECL = re.compile(r"\b(F\w+)\s*:\s*([TI]\w+)\s*;")
FIELD_CREATE = re.compile(r"\b(F\w+)\s*:=\s*(T\w+)\.Create(?:Parented)?\s*(\(([^)]*)\))?", re.I)


def rule_r9(units, rel) -> list[Finding]:
    out = []
    for u in units.values():
        if not u.ring:
            continue
        types = dict(FIELD_DECL.findall(u.text))
        for m in FIELD_CREATE.finditer(u.text):
            name, cls, args = m.group(1), m.group(2), (m.group(4) or "").strip()
            if types.get(name, "T").startswith("I"):
                continue  # interface field: reference counted
            pinned = [f for f, t in types.items() if t.startswith("I")
                      and re.search(rf"\b{f}\s*:=\s*{name}\b", u.text)]
            if pinned:
                continue  # lifetime held by an interface field (ARC)
            if re.search(rf"\b(?:FreeAndNil\s*\(\s*{name}\s*\)|{name}\s*\.\s*Free\b)", u.text):
                continue
            if args.lower().split(",")[0].strip() in {"self", "owner", "aowner"}:
                continue  # component owner frees it
            out.append(Finding("R9", rel(u), f"{name} := {cls}.Create(...) is never freed"))
    return out


CLASS_BLOCK = re.compile(r"(?is)\b(\w+)\s*=\s*class\b(?!\s*;)(?!\s+of\b)(.*?)\n\s*end\s*;")
PUBLIC_METHOD = re.compile(r"(?im)^\s*(?:class\s+)?(?:procedure|function)\s+\w+")


def rule_r10(units, rel) -> list[Finding]:
    out = []
    for u in units.values():
        if not u.ring:
            continue
        lines = u.path.read_text(encoding="utf-8-sig", errors="replace").count("\n") + 1
        if lines > cfg.MAX_UNIT_LINES:
            out.append(Finding("R10", rel(u), f"{lines} lines (> {cfg.MAX_UNIT_LINES})"))
        for m in CLASS_BLOCK.finditer(u.text):
            body = m.group(2)
            publics = re.split(r"(?im)^\s*(?:public|published)\b", body)[1:]
            count = sum(len(PUBLIC_METHOD.findall(re.split(
                r"(?im)^\s*(?:private|protected|strict)\b", p)[0])) for p in publics)
            if count > cfg.MAX_PUBLIC_METHODS:
                out.append(Finding("R10", rel(u),
                                   f"{m.group(1)} has {count} public methods (> {cfg.MAX_PUBLIC_METHODS})"))
    return out


def rule_r11(units, rel) -> list[Finding]:
    graph = {u.lname: [d.lower() for d in u.uses if d.lower() in units] for u in units.values()}
    index, low, stack, on, sccs, counter = {}, {}, [], set(), [], [0]

    def strong(v):  # iterative Tarjan
        work = [(v, iter(graph[v]))]
        index[v] = low[v] = counter[0]; counter[0] += 1
        stack.append(v); on.add(v)
        while work:
            node, it = work[-1]
            advanced = False
            for w in it:
                if w not in index:
                    index[w] = low[w] = counter[0]; counter[0] += 1
                    stack.append(w); on.add(w)
                    work.append((w, iter(graph[w])))
                    advanced = True
                    break
                if w in on:
                    low[node] = min(low[node], index[w])
            if advanced:
                continue
            work.pop()
            if work:
                low[work[-1][0]] = min(low[work[-1][0]], low[node])
            if low[node] == index[node]:
                comp = []
                while True:
                    w = stack.pop(); on.discard(w); comp.append(w)
                    if w == node:
                        break
                if len(comp) > 1:
                    sccs.append(comp)

    for v in graph:
        if v not in index:
            strong(v)
    return [Finding("R11", rel(units[c[0]]), "cycle: " + " <-> ".join(sorted(units[x].name for x in c)))
            for c in sccs]


def rule_r12(units, rel) -> list[Finding]:
    out = []
    for u in units.values():
        if u.kind != "unit" or not u.lname.endswith(".controller"):
            continue
        for dep in u.uses:
            d = dep.lower()
            if u.ring == "desktop" and (d.startswith("system.net.") or d == "rhemalicefood.desktop.api"
                                        or d.startswith("rhemalicefood.desktop.core.http")):
                out.append(Finding("R12", rel(u), f"desktop controller uses transport {dep}; use a gateway"))
            if u.ring == "api" and ring_of(dep) == "infrastructure":
                out.append(Finding("R12", rel(u), f"API controller uses infrastructure {dep}"))
    return out


def rule_aggregates(units, rel) -> list[Finding]:
    return [Finding("AGG", rel(u), f"aggregate unit {u.name} is forbidden; split by functional cohesion (ADR-0028)")
            for u in units.values() if u.lname in cfg.AGGREGATE_UNITS]


# --------------------------------------------------------------------------

def run(root: Path) -> list[Finding]:
    src = root / "src" / "delphi"
    units: dict[str, Unit] = {}
    findings: list[Finding] = []

    def rel(u: Unit) -> str:
        return u.path.relative_to(root).as_posix()

    for path in sorted(list(src.rglob("*.pas")) + list(src.rglob("*.dpr"))):
        unit = load_unit(path, src)
        if unit is None:
            findings.append(Finding("R5", path.relative_to(root).as_posix(), "missing unit declaration"))
            continue
        units[unit.lname] = unit
    findings += rule_r1_r6(units, rel)
    findings += rule_r2(units, rel)
    findings += rule_r3_r4(units, rel)
    findings += rule_r5(units, rel, src)
    findings += rule_r7(units, rel, root)
    findings += rule_r8(units, rel)
    findings += rule_r9(units, rel)
    findings += rule_r10(units, rel)
    findings += rule_r11(units, rel)
    findings += rule_r12(units, rel)
    findings += rule_aggregates(units, rel)
    return findings


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--quiet", action="store_true")
    ap.add_argument("--update-baseline", action="store_true")
    args = ap.parse_args()
    findings = run(args.root.resolve())
    by_rule: dict[str, list[Finding]] = defaultdict(list)
    for f in findings:
        by_rule[f.rule].append(f)
    enforced = 0
    for rule in sorted(by_rule, key=lambda r: (len(r), r)):
        mode = "enforce" if args.strict else cfg.RULE_MODES.get(rule, "report")
        items = by_rule[rule]
        if mode == "enforce":
            enforced += len(items)
        if args.quiet and mode != "enforce":
            continue
        label = "ERROR" if mode == "enforce" else "REPORT"
        for f in items:
            print(f"{label} {f.rule}: {f.path}: {f.message}", file=sys.stderr if mode == "enforce" else sys.stdout)
    counts = {r: len(v) for r, v in sorted(by_rule.items())}
    print(f"Architecture findings: {counts or 'none'}")
    baseline = Path(__file__).with_name("architecture-baseline.json")
    if args.update_baseline:
        baseline.write_text(json.dumps(counts, indent=2) + "\n", encoding="utf-8")
    # Ratchet: legacy debt is tolerated, but no rule count may grow.
    old = json.loads(baseline.read_text(encoding="utf-8")) if baseline.exists() else {}
    grown = [r for r, n in counts.items()
             if cfg.RULE_MODES.get(r) == "ratchet" and n > old.get(r, 0)]
    failed = bool(enforced or grown)
    print(f"Architecture: {'FAIL' if failed else 'PASS'} "
          f"(enforced={enforced}, grown={grown or 'none'})")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
