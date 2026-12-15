#!/usr/bin/env python3
"""Generate the layerdesk wallpapers: one per theme, drawn from the theme's own palette.

    python3 wallpapers/gen.py            # writes wallpapers/<theme>.png (2560x1600, 16:10)
    python3 wallpapers/gen.py standard-dark

Needs rsvg-convert (brew install librsvg / librsvg2-bin). Generated, not downloaded: the colours
match the theme exactly and there is no third-party image licence to carry in a public tarball.
Design "ripples": concentric rings around an off-centre point, two soft colour glows, and a
vertical gradient. Tweak a THEMES entry (or the drawing in svg()) and re-run: iterate freely.
"""
import subprocess
import sys
from pathlib import Path

W, H = 2560, 1600
CX, CY = 1750, 980          # ripple centre
RINGS = 17

# bg: gradient top -> bottom; glows: (colour, opacity, x, y, radius); rings: cycled colours.
THEMES = {
    # Emacs al-standard-dark: black, hl-line green, region blue; keyword cyan, orange, purple, green
    "standard-dark": dict(
        bg=("#000000", "#08080d"),
        glows=[("#20009d", 0.55, 640, 1240, 1150), ("#334815", 0.65, 1900, 260, 950)],
        rings=["#00ffff", "#ce82ff", "#ff7f24", "#44cc44"], ring_opacity=0.34),
    # Emacs al-standard-light: white, hl-line green, region yellow; purple, blue, green, rust
    "standard-light": dict(
        bg=("#ffffff", "#eceef3"),
        glows=[("#b4eeb4", 0.80, 640, 1240, 1150), ("#eedc82", 0.65, 1900, 260, 950)],
        rings=["#800080", "#3a5fcd", "#228b22", "#b6532f"], ring_opacity=0.38),
    # sanityinc-tomorrow-blue: #002451 background, #00346e current-line, #003f8e selection
    "tomorrow-blue": dict(
        bg=("#002451", "#001a3d"),
        glows=[("#003f8e", 0.85, 640, 1240, 1150), ("#00346e", 0.95, 1900, 260, 950)],
        rings=["#bbdaff", "#99ffff", "#ebbbff", "#ffc58f"], ring_opacity=0.36),
}


def svg(t):
    top, bottom = t["bg"]
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
           f'<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">'
           f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>']
    for i, (c, _, _, _, _) in enumerate(t["glows"]):
        out.append(f'<radialGradient id="g{i}"><stop offset="0" stop-color="{c}" stop-opacity="1"/>'
                   f'<stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient>')
    out.append('</defs>')
    out.append(f'<rect width="{W}" height="{H}" fill="url(#bg)"/>')
    for i, (_, op, x, y, r) in enumerate(t["glows"]):
        out.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#g{i})" opacity="{op}"/>')
    for i in range(1, RINGS + 1):
        r = 70 * i ** 1.15
        op = max(0.05, t["ring_opacity"] * (1 - (i - 1) / RINGS) ** 1.3)
        w = 3 if i < 9 else 2
        c = t["rings"][i % len(t["rings"])]
        out.append(f'<circle cx="{CX}" cy="{CY}" r="{r:.0f}" fill="none" stroke="{c}" '
                   f'stroke-width="{w}" opacity="{op:.3f}"/>')
    out.append('</svg>')
    return "\n".join(out)


def main():
    here = Path(__file__).resolve().parent
    names = sys.argv[1:] or list(THEMES)
    for name in names:
        src = here / f"{name}.svg"
        src.write_text(svg(THEMES[name]))
        subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H), str(src), "-o", str(here / f"{name}.png")],
                       check=True)
        src.unlink()
        print(f"{name}.png")


if __name__ == "__main__":
    main()
