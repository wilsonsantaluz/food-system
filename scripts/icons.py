"""Original stroke icons for the VCL client (24x24, designed for this project; no third-party set).

`python scripts/icons.py svg` writes the SVG sources to src/delphi/desktop/icons.
`python scripts/icons.py dfm` embeds the PNGs rendered by IconRasterizer into
RhemAliceFood.Desktop.Core.Icons.dfm (TImageCollection items, one per color variant).
Run scripts/generate-icons.cmd to do both steps with the Delphi/Skia rasterizer.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ICONS = ROOT / "src" / "delphi" / "desktop" / "icons"
PNG = ROOT / "build" / "icons"
DFM = ROOT / "src" / "delphi" / "desktop" / "Core" / "RhemAliceFood.Desktop.Core.Icons.dfm"
RES = ROOT / "src" / "delphi" / "components" / "RhemAliceFood.UI.Icons.res"

# name -> SVG body (stroke = currentColor, replaced per variant)
SHAPES = {
    "dashboard": '<rect x="3" y="3" width="7" height="9" rx="1.5"/><rect x="14" y="3" width="7" height="5" rx="1.5"/>'
                 '<rect x="14" y="12" width="7" height="9" rx="1.5"/><rect x="3" y="16" width="7" height="5" rx="1.5"/>',
    "floor": '<rect x="4" y="8" width="16" height="4" rx="1"/><path d="M7 12v7M17 12v7M9 5h6"/>',
    "catalog": '<path d="M3 7.5 12 3l9 4.5v9L12 21l-9-4.5z"/><path d="M3 7.5 12 12l9-4.5M12 12v9"/>',
    "menus": '<path d="M5 4h11a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3z"/><path d="M5 17a3 3 0 0 1 3-3h11M9 8h6"/>',
    "organization": '<rect x="4" y="3" width="11" height="18" rx="1"/><path d="M15 9h5v12h-5M8 7h3M8 11h3M8 15h3M9 21v-3h1v3"/>',
    "users": '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>',
    "settings": '<circle cx="12" cy="12" r="3"/><path d="M12 2.8l1.6 2.4 2.8-.6.6 2.8 2.4 1.6-1.3 2.6 1.3 2.6-2.4 1.6-.6 2.8-2.8-.6L12 21.2l-1.6-2.4-2.8.6-.6-2.8L4.6 15l1.3-2.6L4.6 9.6 7 8l.6-2.8 2.8.6z"/>',
    "logout": '<path d="M14 4H6a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h8"/><path d="M10 12h11M17 8l4 4-4 4"/>',
    "bell": '<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
    "sun": '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
    "moon": '<path d="M20 14.5A8 8 0 0 1 9.5 4 8 8 0 1 0 20 14.5z"/>',
    "utensils": '<path d="M6 3v7a2 2 0 0 0 2 2h0a2 2 0 0 0 2-2V3M8 3v18"/><path d="M17 21V3c-2 1.5-3 4-3 7v3h3"/>',
    "check": '<circle cx="12" cy="12" r="9"/><path d="m8 12 3 3 5-6"/>',
    "alert": '<circle cx="12" cy="12" r="9"/><path d="M12 7v6M12 16.5v.5"/>',
    "revenue": '<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6 9v.01M18 15v.01"/>',
    "orders": '<path d="M6 3h12v18l-2-1.5-2 1.5-2-1.5-2 1.5-2-1.5L6 21z"/><path d="M9 8h6M9 12h6M9 16h3"/>',
    "occupancy": '<path d="M6 11V7a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v4"/><path d="M4 11h16v5H4zM6 16v3M18 16v3"/>',
    "ticket": '<path d="M3 17l6-6 4 4 8-8"/><path d="M15 7h6v6"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "minus": '<path d="M5 12h14"/>',
    "printer": '<path d="M7 9V3h10v6"/><rect x="3" y="9" width="18" height="8" rx="2"/><path d="M7 14h10v7H7z"/>',
    "refresh": '<path d="M20 11a8 8 0 0 0-14.5-4.5L4 8"/><path d="M4 3v5h5"/><path d="M4 13a8 8 0 0 0 14.5 4.5L20 16"/><path d="M20 21v-5h-5"/>',
    "collapse": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M9 4v16M15 10l-2 2 2 2"/>',
    "user": '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
    "chart": '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    "pie": '<path d="M12 3a9 9 0 1 0 9 9h-9z"/><path d="M15 3.5A9 9 0 0 1 20.5 9H15z"/>',
    "list": '<path d="M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01"/>',
    "bolt": '<path d="M13 2 4 14h7l-1 8 9-12h-7z"/>',
    # Acoes e componentes RhemAlice-Food (desenho proprio no estilo de traco de 24 px).
    "edit": '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
    "save": '<path d="M5 3h11l4 4v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1z"/><path d="M8 3v5h7V3M8 21v-7h8v7"/>',
    "x": '<path d="M6 6l12 12M18 6 6 18"/>',
    "trash": '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13a1 1 0 0 0 1 1h8a1 1 0 0 0 1-1l1-13M9 7V4h6v3"/>',
    "ban": '<circle cx="12" cy="12" r="9"/><path d="M5.6 5.6l12.8 12.8"/>',
    "search": '<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>',
    "filter": '<path d="M3 5h18l-7 8v6l-4 2v-8z"/>',
    "download": '<path d="M12 4v11M7 10l5 5 5-5M5 20h14"/>',
    "upload": '<path d="M12 20V9M7 14l5-5 5 5M5 4h14"/>',
    "columns": '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M9 4v16M15 4v16"/>',
    "sort": '<path d="M8 4v16M4 8l4-4 4 4M16 20V4M12 16l4 4 4-4"/>',
    "arrow-up": '<path d="M12 19V5M6 11l6-6 6 6"/>',
    "arrow-down": '<path d="M12 5v14M6 13l6 6 6-6"/>',
    "arrow-left": '<path d="M19 12H5M11 6l-6 6 6 6"/>',
    "arrow-right": '<path d="M5 12h14M13 6l6 6-6 6"/>',
    "chevron-left": '<path d="m15 6-6 6 6 6"/>',
    "chevron-right": '<path d="m9 6 6 6-6 6"/>',
    "chevron-down": '<path d="m6 9 6 6 6-6"/>',
    "image": '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="m21 16-5-5-9 9"/>',
    "image-off": '<path d="M3 3l18 18"/><path d="M21 15V6a2 2 0 0 0-2-2H9M3 7v11a2 2 0 0 0 2 2h12"/><path d="m3 16 5-5 3 3"/>',
    "more-vertical": '<path d="M12 5h.01M12 12h.01M12 19h.01" stroke-width="3"/>',
    "check-mark": '<path d="m5 12 5 5 9-10"/>',
    "inbox": '<path d="M3 13h5l2 3h4l2-3h5"/><path d="M5 5h14l2 8v6a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1v-6z"/>',
    "loader": '<path d="M12 3a9 9 0 1 0 9 9"/>',
    "map": '<path d="M9 4 3 6v14l6-2 6 2 6-2V4l-6 2z"/><path d="M9 4v14M15 6v14"/>',
    "tag": '<path d="M3 12V4a1 1 0 0 1 1-1h8l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>',
    "ruler": '<rect x="2" y="7" width="20" height="10" rx="1.5"/><path d="M6 7v4M10 7v3M14 7v4M18 7v3"/>',
    "currency": '<path d="M12 3v18M17 7.5A4 3.5 0 0 0 13 5h-2a3.5 3.5 0 0 0 0 7h2a3.5 3.5 0 0 1 0 7h-2a4 3.5 0 0 1-4-2.5"/>',
    "shield": '<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/>',
    "store": '<path d="M4 9 5.5 4h13L20 9"/><path d="M4 9a2.7 2.7 0 0 0 5.3 0 2.7 2.7 0 0 0 5.4 0 2.7 2.7 0 0 0 5.3 0"/><path d="M5 11v9h14v-9M10 20v-5h4v5"/>',
    "info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>',
    "layers": '<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>',
    "seat": '<path d="M7 4h10v8H7zM5 12h14v3H5zM7 15v5M17 15v5"/>',
    "tablet": '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M11 17.5h2"/>',
    "key": '<circle cx="8" cy="15" r="4"/><path d="m11 12 9-9M17 6l3 3M14 9l2 2"/>',
}

# Variant -> stroke color. Light: dark surfaces (sidebar #16232D, dark theme);
# Dark: light theme surfaces; Accent: KPI and brand marks on both themes.
VARIANTS = {"Light": "#E5E7EB", "Dark": "#334155", "Accent": "#14B8A6", "White": "#FFFFFF"}
SIZES = (24, 48)


def svg(name, color):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" '
            f'stroke="{color}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{SHAPES[name]}</svg>\n')


def write_svgs():
    ICONS.mkdir(parents=True, exist_ok=True)
    for name in SHAPES:
        (ICONS / f"{name}.svg").write_text(svg(name, "currentColor"), encoding="utf-8")
    # Colored copies consumed by the rasterizer (not versioned).
    for variant, color in VARIANTS.items():
        target = PNG / "svg" / variant
        target.mkdir(parents=True, exist_ok=True)
        for name in SHAPES:
            (target / f"{name}.svg").write_text(svg(name, color), encoding="utf-8")


def hex_block(data, indent):
    text = data.hex().upper()
    lines = [text[i:i + 64] for i in range(0, len(text), 64)]
    pad = " " * indent
    return "{\n" + "\n".join(pad + line for line in lines) + "}"


def write_dfm():
    out = ["object IconsModule: TIconsModule", "  Height = 320", "  Width = 480"]
    left = 48
    for variant in VARIANTS:
        out += [f"  object ImageCollection{variant}: TImageCollection", "    Images = <"]
        items = []
        for name in SHAPES:
            sources = []
            for size in SIZES:
                data = (PNG / "png" / variant / f"{name}-{size}.png").read_bytes()
                sources.append("          item\n            Image.Data = " + hex_block(data, 14) + "\n          end")
            items.append(f"      item\n        Name = '{name}'\n        SourceImages = <\n" +
                         "\n".join(sources) + ">\n      end")
        out.append("\n".join(items) + ">")
        out += [f"    Left = {left}", "    Top = 40", "  end"]
        left += 120
    out.append("end")
    DFM.write_bytes(("\r\n".join(out) + "\r\n").encode("ascii"))


def _res_entry(name, data):
    """One RT_RCDATA entry of a 32-bit .res file (named resource, neutral language)."""
    import struct
    rtype = struct.pack("<HH", 0xFFFF, 10)  # RT_RCDATA
    rname = (name + "\0").encode("utf-16-le")
    head = rtype + rname
    if len(head) % 4:
        head += b"\0" * (4 - len(head) % 4)
    tail = struct.pack("<IHHII", 0, 0x1030, 0, 0, 0)
    header_size = 8 + len(head) + len(tail)
    block = struct.pack("<II", len(data), header_size) + head + tail + data
    if len(block) % 4:
        block += b"\0" * (4 - len(block) % 4)
    return block


def write_res():
    """White mask PNGs (24/48 px) as RCDATA RHEMICON_<NAME>_<SIZE> for the component package.
    Components tint the mask with the active design token, so one set serves every theme."""
    import struct
    out = bytearray(struct.pack("<IIHHHHIHHII", 0, 32, 0xFFFF, 0, 0xFFFF, 0, 0, 0, 0, 0, 0))
    for name in sorted(SHAPES):
        for size in SIZES:
            data = (PNG / "png" / "White" / f"{name}-{size}.png").read_bytes()
            out += _res_entry(f"RHEMICON_{name.upper().replace('-', '_')}_{size}", data)
    RES.write_bytes(bytes(out))


if __name__ == "__main__":
    {"svg": write_svgs, "dfm": write_dfm, "res": write_res}[sys.argv[1]]()
    print("ok", sys.argv[1], len(SHAPES), "icons")
