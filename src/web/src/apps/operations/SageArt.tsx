import { Box } from "@mui/material";

/**
 * Arte gastronômica institucional do login: prato, talheres, taça e guarnições desenhados
 * em SVG local. É puramente decorativa (aria-hidden) e não usa imagens, fontes ou CDNs.
 */
export function SageArt() {
  return <Box aria-hidden="true" focusable="false" component="svg" viewBox="0 0 800 1000"
    preserveAspectRatio="xMidYMid slice"
    sx={{ position: "absolute", inset: 0, width: "100%", height: "100%", display: "block" }}>
    <defs>
      <linearGradient id="sageArtPlate" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stopColor="#f3efe4" stopOpacity="0.10" />
        <stop offset="100%" stopColor="#f3efe4" stopOpacity="0.02" />
      </linearGradient>
      <radialGradient id="sageArtFood" cx="42%" cy="38%" r="70%">
        <stop offset="0%" stopColor="#a9c4ae" stopOpacity="0.75" />
        <stop offset="70%" stopColor="#7e9479" stopOpacity="0.55" />
        <stop offset="100%" stopColor="#5c7358" stopOpacity="0.45" />
      </radialGradient>
      <linearGradient id="sageArtChampagne" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0%" stopColor="#e7d3a4" stopOpacity="0.55" />
        <stop offset="100%" stopColor="#bfa26a" stopOpacity="0.85" />
      </linearGradient>
    </defs>

    {/* Aros institucionais */}
    <circle cx="430" cy="612" r="330" fill="none" stroke="#c9ad78" strokeOpacity="0.16" strokeWidth="1" />
    <circle cx="430" cy="612" r="292" fill="none" stroke="#f3efe4" strokeOpacity="0.10" strokeWidth="1" strokeDasharray="2 9" />

    {/* Prato principal */}
    <ellipse cx="430" cy="618" rx="238" ry="232" fill="url(#sageArtPlate)" stroke="#f3efe4" strokeOpacity="0.30" strokeWidth="2" />
    <ellipse cx="430" cy="618" rx="204" ry="198" fill="none" stroke="#c9ad78" strokeOpacity="0.26" strokeWidth="1.5" />
    <ellipse cx="430" cy="618" rx="172" ry="166" fill="#0f2a20" fillOpacity="0.20" stroke="#f3efe4" strokeOpacity="0.14" />

    {/* Preparação do prato */}
    <path d="M300 618c18-58 64-92 126-94 62-2 108 26 132 76 16 34-8 74-52 88-48 15-104 15-152 1-40-12-66-38-54-71Z"
      fill="url(#sageArtFood)" />
    <ellipse cx="398" cy="592" rx="66" ry="42" fill="#bfa26a" fillOpacity="0.72" transform="rotate(-14 398 592)" />
    <ellipse cx="398" cy="592" rx="46" ry="26" fill="#d8c294" fillOpacity="0.35" transform="rotate(-14 398 592)" />
    <path d="M330 660c44 22 108 24 158 2" fill="none" stroke="#e7d3a4" strokeOpacity="0.55" strokeWidth="3" strokeLinecap="round" />
    <path d="M472 574c22 12 38 30 44 52" fill="none" stroke="#e7d3a4" strokeOpacity="0.40" strokeWidth="2.5" strokeLinecap="round" />

    {/* Guarnições e ervas */}
    <g fill="#8fa68c" fillOpacity="0.85">
      <ellipse cx="470" cy="628" rx="20" ry="8" transform="rotate(-32 470 628)" />
      <ellipse cx="492" cy="646" rx="18" ry="7" transform="rotate(18 492 646)" />
      <ellipse cx="452" cy="652" rx="16" ry="7" transform="rotate(44 452 652)" />
    </g>
    <path d="M470 624c14-18 30-28 52-30" fill="none" stroke="#8fa68c" strokeOpacity="0.7" strokeWidth="2" strokeLinecap="round" />
    <g fill="#bfa26a" fillOpacity="0.65">
      <circle cx="356" cy="606" r="4" /><circle cx="372" cy="616" r="3" /><circle cx="344" cy="620" r="3" />
    </g>

    {/* Vapor */}
    <g fill="none" stroke="#f3efe4" strokeOpacity="0.22" strokeWidth="2" strokeLinecap="round">
      <path d="M392 512c-16-26 14-40 0-66" />
      <path d="M430 498c-16-28 16-44 2-72" />
      <path d="M468 512c-14-24 14-38 2-62" />
    </g>

    {/* Garfo */}
    <g stroke="#f3efe4" strokeOpacity="0.34" strokeLinecap="round" fill="none">
      <path d="M132 468v104" strokeWidth="9" />
      <path d="M112 404v76M126 404v70M140 404v70M154 404v76" strokeWidth="5" />
      <path d="M132 572v250" strokeWidth="10" />
    </g>

    {/* Faca */}
    <g stroke="#f3efe4" strokeOpacity="0.34" strokeLinecap="round" fill="none">
      <path d="M700 404c22 18 26 66 20 112-4 32-16 44-28 44V404Z" strokeWidth="6" fill="#f3efe4" fillOpacity="0.06" />
      <path d="M692 560v262" strokeWidth="10" />
    </g>

    {/* Taça de champagne */}
    <g transform="translate(626 214)">
      <path d="M-48-58h96c0 54-18 94-48 100-30-6-48-46-48-100Z" fill="#f3efe4" fillOpacity="0.05" stroke="#f3efe4" strokeOpacity="0.32" strokeWidth="2" />
      <path d="M-44-24h88c-3 32-19 56-44 62-25-6-41-30-44-62Z" fill="url(#sageArtChampagne)" />
      <path d="M-34-38c4 8 2 16 8 22M-10-44c4 8 2 18 8 24M16-40c4 8 2 16 8 22" stroke="#f3efe4" strokeOpacity="0.5" strokeWidth="1.5" fill="none" strokeLinecap="round" />
      <path d="M0 42v104" stroke="#f3efe4" strokeOpacity="0.32" strokeWidth="2" />
      <ellipse cx="0" cy="150" rx="42" ry="8" fill="none" stroke="#f3efe4" strokeOpacity="0.28" strokeWidth="2" />
    </g>

    {/* Rodela de cítrico */}
    <g transform="translate(148 214)">
      <circle r="60" fill="#bfa26a" fillOpacity="0.10" stroke="#c9ad78" strokeOpacity="0.55" strokeWidth="2" />
      <circle r="50" fill="none" stroke="#c9ad78" strokeOpacity="0.35" strokeWidth="1.5" />
      <g stroke="#c9ad78" strokeOpacity="0.45" strokeWidth="1.5">
        <path d="M0-50V50M-50 0H50M-35-35 35 35M-35 35 35-35" />
      </g>
      <circle r="6" fill="#c9ad78" fillOpacity="0.6" />
    </g>

    {/* Ramo de ervas no canto inferior esquerdo */}
    <g transform="translate(120 830)" stroke="#8fa68c" strokeOpacity="0.55" fill="none" strokeWidth="2" strokeLinecap="round">
      <path d="M0 60C26 10 62-22 108-46" />
      <ellipse cx="18" cy="26" rx="14" ry="6" fill="#8fa68c" fillOpacity="0.5" stroke="none" transform="rotate(-48 18 26)" />
      <ellipse cx="48" cy="2" rx="15" ry="6" fill="#8fa68c" fillOpacity="0.5" stroke="none" transform="rotate(-38 48 2)" />
      <ellipse cx="82" cy="-22" rx="15" ry="6" fill="#8fa68c" fillOpacity="0.5" stroke="none" transform="rotate(-28 82 -22)" />
    </g>
  </Box>;
}
