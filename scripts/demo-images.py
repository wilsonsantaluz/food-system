"""Original food illustrations for the RhemAlice-Food demo database (CC0, made for this project).

`python scripts/demo-images.py <output dir>` writes one SVG per demo product code. The SVGs are
rasterized to PNG by src/delphi/tools/SvgRender.dpr (Skia shipped with Delphi) and uploaded by
scripts/demo-seed.py through the product image API. No photo or third-party artwork is used.
"""
import math
import pathlib
import random
import sys

W, H = 960, 720


def background(rnd, tone):
    a, b = tone
    spots = "".join(
        f'<circle cx="{rnd.randint(0, W)}" cy="{rnd.randint(0, H)}" r="{rnd.randint(40, 160)}" fill="#ffffff" opacity="0.025"/>'
        for _ in range(10))
    return (f'<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/>'
            f'<stop offset="1" stop-color="{b}"/></linearGradient>'
            '<radialGradient id="glow" cx="0.5" cy="0.45" r="0.6"><stop offset="0" stop-color="#ffffff" stop-opacity="0.10"/>'
            '<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient></defs>'
            f'<rect width="{W}" height="{H}" fill="url(#bg)"/>{spots}<rect width="{W}" height="{H}" fill="url(#glow)"/>')


def shadow(cx, cy, rx, ry, opacity=0.35):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#000000" opacity="{opacity}"/>'


def plate(cx=480, cy=380, r=270):
    return (shadow(cx + 14, cy + 26, r, r * 0.92) +
            f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#f4f1ea"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.78}" fill="#ffffff"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.78}" fill="none" stroke="#e7e1d6" stroke-width="6"/>')


def herbs(rnd, cx, cy, spread, count=10):
    out = ""
    for _ in range(count):
        x, y = cx + rnd.uniform(-spread, spread), cy + rnd.uniform(-spread, spread)
        ang = rnd.uniform(0, 180)
        out += (f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="16" ry="7" fill="{rnd.choice(["#3f8f3a", "#5fae4c", "#2f7a34"])}" '
                f'transform="rotate({ang:.0f} {x:.0f} {y:.0f})"/>')
    return out


def steak(rnd):
    out = plate()
    for i in range(5):
        x = 330 + i * 62
        out += (f'<g transform="rotate(-18 {x} 360)"><rect x="{x}" y="250" width="58" height="210" rx="18" fill="#7a2e1d"/>'
                f'<rect x="{x + 8}" y="262" width="42" height="186" rx="14" fill="#c4473a"/>'
                f'<rect x="{x + 18}" y="276" width="22" height="158" rx="10" fill="#e07a6b"/></g>')
    out += '<path d="M330 470 q150 60 300 0" stroke="#5b3a1a" stroke-width="10" fill="none" stroke-linecap="round" opacity="0.6"/>'
    out += "".join(f'<rect x="{560 + rnd.randint(0, 90)}" y="{430 + rnd.randint(0, 60)}" width="70" height="18" rx="8" '
                   f'fill="#f2c14e" transform="rotate({rnd.randint(-30, 30)} 600 460)"/>' for _ in range(6))
    return out + herbs(rnd, 380, 470, 40, 8)


def rice_beans(rnd, meat="#8a3b22", extra="#e8b04a"):
    out = plate()
    out += '<ellipse cx="400" cy="320" rx="110" ry="80" fill="#fbf8f1"/>'
    out += "".join(f'<ellipse cx="{400 + rnd.randint(-90, 90)}" cy="{320 + rnd.randint(-60, 60)}" rx="7" ry="3" fill="#ece5d6"/>'
                   for _ in range(40))
    out += '<ellipse cx="560" cy="330" rx="100" ry="76" fill="#3b2418"/>'
    out += "".join(f'<circle cx="{560 + rnd.randint(-80, 80)}" cy="{330 + rnd.randint(-55, 55)}" r="7" fill="#5a3526"/>'
                   for _ in range(30))
    out += f'<rect x="380" y="400" width="200" height="80" rx="30" fill="{meat}"/><rect x="392" y="410" width="176" height="58" rx="24" fill="#b0562f"/>'
    out += "".join(f'<rect x="{560 + i * 20}" y="{440 - i * 8}" width="16" height="70" rx="6" fill="{extra}" '
                   f'transform="rotate(20 600 460)"/>' for i in range(5))
    return out + herbs(rnd, 470, 300, 160, 12)


def stew(rnd, broth="#c75b2a", pieces=("#f5e6c8", "#e94f37", "#ffd166")):
    out = shadow(494, 410, 270, 240)
    out += '<circle cx="480" cy="380" r="270" fill="#5c3b27"/><circle cx="480" cy="380" r="235" fill="#3d2618"/>'
    out += f'<circle cx="480" cy="380" r="215" fill="{broth}"/>'
    for _ in range(26):
        x, y = 480 + rnd.uniform(-160, 160), 380 + rnd.uniform(-160, 160)
        if math.hypot(x - 480, y - 380) < 185:
            out += f'<rect x="{x:.0f}" y="{y:.0f}" width="{rnd.randint(24, 52)}" height="{rnd.randint(18, 34)}" rx="10" fill="{rnd.choice(pieces)}" transform="rotate({rnd.randint(0, 90)} {x:.0f} {y:.0f})"/>'
    return out + herbs(rnd, 480, 380, 150, 16)


def fried(rnd, color="#d9912e", count=6, shape="circle"):
    out = plate()
    for i in range(count):
        ang = i / count * math.tau
        x, y = 480 + math.cos(ang) * 120, 380 + math.sin(ang) * 110
        if shape == "circle":
            out += (f'<circle cx="{x:.0f}" cy="{y:.0f}" r="62" fill="#9a5a1c"/><circle cx="{x - 8:.0f}" cy="{y - 8:.0f}" r="54" fill="{color}"/>'
                    f'<circle cx="{x - 24:.0f}" cy="{y - 24:.0f}" r="14" fill="#ffffff" opacity="0.25"/>')
        else:
            out += (f'<path d="M{x - 70:.0f} {y + 20:.0f} q70 -110 140 0 z" fill="#9a5a1c"/>'
                    f'<path d="M{x - 62:.0f} {y + 12:.0f} q62 -96 124 0 z" fill="{color}"/>')
    out += '<circle cx="480" cy="380" r="46" fill="#f7f1e3"/><circle cx="480" cy="380" r="34" fill="#f4c542"/>'
    return out + herbs(rnd, 480, 380, 60, 4)


def fries(rnd, color="#f1c24b"):
    out = shadow(490, 600, 190, 40)
    for _ in range(26):
        x = 360 + rnd.randint(0, 240)
        out += (f'<rect x="{x}" y="{170 + rnd.randint(0, 80)}" width="26" height="{220 + rnd.randint(0, 60)}" rx="8" '
                f'fill="{color}" stroke="#c98d22" stroke-width="3" transform="rotate({rnd.randint(-14, 14)} {x} 400)"/>')
    out += '<path d="M330 330 h300 l-40 270 h-220 z" fill="#c43d45"/><path d="M330 330 h300 l-8 50 h-284 z" fill="#a1313a"/>'
    out += '<path d="M390 420 h180" stroke="#ffffff" stroke-width="10" opacity="0.8"/>'
    return out


def pasta(rnd, sauce="#c0392b"):
    out = plate()
    for i in range(34):
        r = rnd.randint(40, 170)
        a0 = rnd.uniform(0, math.tau)
        x1, y1 = 480 + math.cos(a0) * r, 380 + math.sin(a0) * r * 0.85
        x2, y2 = 480 + math.cos(a0 + 2.2) * r, 380 + math.sin(a0 + 2.2) * r * 0.85
        out += f'<path d="M{x1:.0f} {y1:.0f} Q480 380 {x2:.0f} {y2:.0f}" stroke="#f3d48b" stroke-width="9" fill="none" stroke-linecap="round"/>'
    out += f'<ellipse cx="480" cy="360" rx="120" ry="90" fill="{sauce}" opacity="0.92"/>'
    out += "".join(f'<circle cx="{480 + rnd.randint(-80, 80)}" cy="{360 + rnd.randint(-55, 55)}" r="{rnd.randint(8, 16)}" fill="#7d1f16" opacity="0.7"/>' for _ in range(10))
    return out + herbs(rnd, 480, 340, 70, 8)


def salad(rnd, accent="#e94f37"):
    out = shadow(494, 410, 270, 240)
    out += '<circle cx="480" cy="380" r="270" fill="#eef2f3"/><circle cx="480" cy="380" r="235" fill="#ffffff"/>'
    for _ in range(40):
        x, y = 480 + rnd.uniform(-170, 170), 380 + rnd.uniform(-170, 170)
        if math.hypot(x - 480, y - 380) < 200:
            out += f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{rnd.randint(30, 52)}" ry="{rnd.randint(16, 26)}" fill="{rnd.choice(["#5fae4c", "#7cc35a", "#3f8f3a", "#a7d672"])}" transform="rotate({rnd.randint(0, 180)} {x:.0f} {y:.0f})"/>'
    for _ in range(9):
        x, y = 480 + rnd.uniform(-140, 140), 380 + rnd.uniform(-140, 140)
        out += f'<circle cx="{x:.0f}" cy="{y:.0f}" r="22" fill="{accent}"/><circle cx="{x - 6:.0f}" cy="{y - 6:.0f}" r="6" fill="#ffffff" opacity="0.4"/>'
    for _ in range(7):
        x, y = 480 + rnd.uniform(-130, 130), 380 + rnd.uniform(-130, 130)
        out += f'<rect x="{x:.0f}" y="{y:.0f}" width="34" height="26" rx="6" fill="#f6e7b4"/>'
    return out


def glass(rnd, liquid="#f39c12", ice=True, garnish="#f4d03f", bottle=False):
    out = shadow(490, 620, 150, 30)
    if bottle:
        out += ('<rect x="560" y="200" width="90" height="400" rx="26" fill="#4a2a12"/><rect x="585" y="120" width="40" height="110" rx="10" fill="#4a2a12"/>'
                '<rect x="570" y="330" width="70" height="120" rx="8" fill="#f2c14e"/>')
    out += '<path d="M360 230 h220 l-24 380 h-172 z" fill="#ffffff" opacity="0.22" stroke="#ffffff" stroke-width="5"/>'
    out += f'<path d="M370 300 h200 l-19 302 h-162 z" fill="{liquid}" opacity="0.92"/>'
    if ice:
        out += "".join(f'<rect x="{395 + i * 48}" y="{310 + (i % 2) * 30}" width="46" height="46" rx="8" fill="#ffffff" opacity="0.45" transform="rotate({rnd.randint(-20, 20)} {418 + i * 48} 340)"/>' for i in range(3))
    out += '<rect x="500" y="150" width="14" height="260" rx="6" fill="#e74c3c" transform="rotate(14 507 280)"/>'
    if garnish:
        out += f'<circle cx="580" cy="240" r="48" fill="{garnish}"/><circle cx="580" cy="240" r="38" fill="#ffffff" opacity="0.35"/>'
        out += "".join(f'<path d="M580 240 L{580 + math.cos(a) * 38:.0f} {240 + math.sin(a) * 38:.0f}" stroke="{garnish}" stroke-width="4"/>' for a in [i * math.pi / 4 for i in range(8)])
    return out


def coffee(rnd, foam=True):
    out = shadow(494, 470, 230, 70)
    out += '<ellipse cx="480" cy="450" rx="230" ry="70" fill="#f4f1ea"/><ellipse cx="480" cy="440" rx="190" ry="54" fill="#ffffff"/>'
    out += '<path d="M330 300 h300 v80 q0 100 -150 100 q-150 0 -150 -100 z" fill="#ffffff"/>'
    out += '<path d="M630 320 q80 0 80 50 q0 50 -80 50" stroke="#ffffff" stroke-width="26" fill="none"/>'
    out += '<ellipse cx="480" cy="300" rx="150" ry="40" fill="#5a3420"/>'
    if foam:
        out += '<ellipse cx="480" cy="300" rx="120" ry="30" fill="#d9b48f"/><path d="M430 300 q50 -30 100 0 q-50 30 -100 0" fill="#f3e2cc"/>'
    out += "".join(f'<path d="M{430 + i * 50} 240 q-20 -40 0 -80 q20 -40 0 -80" stroke="#ffffff" stroke-width="8" fill="none" opacity="0.35" stroke-linecap="round"/>' for i in range(3))
    return out


def dessert(rnd, kind="pudim"):
    out = plate(r=250)
    if kind == "pudim":
        out += '<path d="M340 420 q0 -150 140 -150 q140 0 140 150 z" fill="#f2b84b"/><ellipse cx="480" cy="420" rx="140" ry="36" fill="#e3a43d"/>'
        out += '<ellipse cx="480" cy="290" rx="92" ry="26" fill="#8a4a12"/><path d="M400 300 q-10 60 0 90 M560 300 q10 60 0 90" stroke="#8a4a12" stroke-width="18" fill="none" stroke-linecap="round"/>'
    elif kind == "chocolate":
        out += '<path d="M350 430 q0 -170 130 -170 q130 0 130 170 z" fill="#4a2517"/><ellipse cx="480" cy="430" rx="130" ry="30" fill="#3a1c11"/>'
        out += '<circle cx="600" cy="290" r="62" fill="#fbf3e4"/><circle cx="585" cy="275" r="14" fill="#ffffff"/>'
        out += '<path d="M400 360 q80 -40 160 0" stroke="#7b3f24" stroke-width="10" fill="none"/>'
    elif kind == "mousse":
        out += '<path d="M380 250 h200 l-20 230 h-160 z" fill="#ffffff" opacity="0.3" stroke="#ffffff" stroke-width="5"/>'
        out += '<path d="M388 300 h184 l-15 172 h-154 z" fill="#f7d774"/><ellipse cx="480" cy="300" rx="92" ry="20" fill="#f4c542"/>'
        out += "".join(f'<circle cx="{450 + i * 24}" cy="298" r="7" fill="#3b2a1a"/>' for i in range(3))
    else:  # torta
        out += '<path d="M330 430 L480 250 L630 430 z" fill="#f6e7a1"/><path d="M330 430 L630 430 L620 460 L340 460 z" fill="#d4a259"/>'
        out += '<path d="M370 380 L480 260 L590 380" fill="#ffffff" opacity="0.8"/>'
        out += '<circle cx="480" cy="300" r="26" fill="#a3d977"/>'
    out += "".join(f'<circle cx="{480 + rnd.randint(-180, 180)}" cy="{380 + rnd.randint(110, 150)}" r="6" fill="#e94f37"/>' for _ in range(5))
    return out


# code -> (drawing, background tone)
DARK = ("#1f2937", "#0f172a")
WOOD = ("#3b2a20", "#1c1410")
SLATE = ("#26323f", "#111827")
TEAL = ("#134e4a", "#0b1f24")
ART = {
    "ENT01": (lambda r: fried(r, "#d9912e", 6), WOOD),
    "ENT02": (lambda r: fried(r, "#e3b04b", 4, "half"), WOOD),
    "ENT03": (lambda r: stew(r, "#5a3526", ("#7b4a32", "#f5e6c8", "#3f8f3a")), DARK),
    "PRA01": (lambda r: rice_beans(r), SLATE),
    "PRA02": (lambda r: steak(r), DARK),
    "PRA03": (lambda r: stew(r), TEAL),
    "PRA04": (lambda r: stew(r, "#2c1810", ("#7a2e1d", "#5a3526", "#f2c14e", "#3f8f3a")), WOOD),
    "BEB01": (lambda r: glass(r, "#f39c12", True, "#f5b041"), TEAL),
    "BEB02": (lambda r: glass(r, "#3b1f0f", True, None), DARK),
    "BEB03": (lambda r: glass(r, "#d6eaf8", False, None), SLATE),
    "BEB04": (lambda r: glass(r, "#c5e17a", True, "#a3d977"), TEAL),
    "SOB01": (lambda r: dessert(r, "pudim"), WOOD),
    "SOB02": (lambda r: dessert(r, "chocolate"), DARK),
    "GRL01": (lambda r: steak(r), DARK),
    "GRL02": (lambda r: rice_beans(r, "#6b2a17", "#e8b04a"), SLATE),
    "GRL03": (lambda r: rice_beans(r, "#c98d4a", "#a7d672"), WOOD),
    "MAS01": (lambda r: pasta(r, "#b03a2e"), SLATE),
    "MAS02": (lambda r: pasta(r, "#d35400"), DARK),
    "MAS03": (lambda r: stew(r, "#e9dcc0", ("#6b4f3a", "#8c6d51", "#3f8f3a")), WOOD),
    "SAL01": (lambda r: salad(r, "#f6e7b4"), TEAL),
    "SAL02": (lambda r: salad(r, "#e94f37"), SLATE),
    "CAF01": (lambda r: coffee(r, False), WOOD),
    "CAF02": (lambda r: coffee(r, True), WOOD),
    "BEB05": (lambda r: glass(r, "#f1c40f", False, None, True), DARK),
    "BEB06": (lambda r: glass(r, "#eaf2f8", True, "#f9e79f"), SLATE),
    "SOB03": (lambda r: dessert(r, "chocolate"), WOOD),
    "SOB04": (lambda r: dessert(r, "mousse"), TEAL),
    "SOB05": (lambda r: dessert(r, "torta"), SLATE),
    "POR01": (lambda r: fries(r), DARK),
    "POR02": (lambda r: fries(r, "#f5deb3"), WOOD),
}


def main(target):
    out = pathlib.Path(target)
    out.mkdir(parents=True, exist_ok=True)
    for code, (draw, tone) in ART.items():
        rnd = random.Random(code)  # determinístico: mesma imagem a cada execução
        body = background(rnd, tone) + draw(rnd)
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{body}</svg>\n'
        (out / f"{code}.svg").write_text(svg, encoding="utf-8")
    print("ok", len(ART), "illustrations in", out)


if __name__ == "__main__":
    main(sys.argv[1])
