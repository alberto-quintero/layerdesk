#!/usr/bin/env python3
"""Generate the layerdesk wallpapers: one per theme, drawn from the theme's own palette.

    python3 wallpapers/gen.py            # writes wallpapers/<theme>.png (2560x1600, 16:10)
    python3 wallpapers/gen.py standard-dark

Needs rsvg-convert (brew install librsvg / librsvg2-bin). Generated, not downloaded: the colours
match the theme exactly and there is no third-party image licence to carry in a public tarball.
Design "ripples": the layerdesk mark (three stacked layers, docs/img/layerdesk-mark.svg) at an
off-centre point with concentric rings spreading out from it, two soft colour glows, and a vertical
gradient. Tweak a THEMES entry (or the drawing in svg()) and re-run: iterate freely.
"""
import subprocess
import sys
from pathlib import Path

W, H = 2560, 1600
CX, CY = 1750, 980          # ripple centre
RINGS = 17
FIRST_RING = 3              # rings 1..2 would sit under the mark
MARK_SCALE = 1.15           # the mark is 512 units wide at scale 1
# the mark's three layers, bottom -> top: (centre y, half height) in the 512x512 mark space
MARK_LAYERS = [(396, 72), (296, 72), (196, 72)]

# bg: gradient top -> bottom; glows: (colour, opacity, x, y, radius); rings: cycled colours;
# mark: (bottom, middle, top) layer colours and one opacity.
THEMES = {
    # Emacs al-standard-dark: black, hl-line green, region blue; keyword cyan, orange, purple, green
    "standard-dark": dict(
        bg=("#000000", "#08080d"),
        glows=[("#20009d", 0.55, 640, 1240, 1150), ("#334815", 0.65, 1900, 260, 950)],
        rings=["#00ffff", "#ce82ff", "#ff7f24", "#44cc44"], ring_opacity=0.34,
        mark=("#44475a", "#bd93f9", "#8be9fd"), mark_opacity=0.92),
    # Emacs al-standard-light: white, hl-line green, region yellow; purple, blue, green, rust
    "standard-light": dict(
        bg=("#ffffff", "#eceef3"),
        glows=[("#b4eeb4", 0.80, 640, 1240, 1150), ("#eedc82", 0.65, 1900, 260, 950)],
        rings=["#800080", "#3a5fcd", "#228b22", "#b6532f"], ring_opacity=0.38,
        mark=("#b9bfd0", "#a05ac8", "#3a5fcd"), mark_opacity=0.92),
    # sanityinc-tomorrow-blue: #002451 background, #00346e current-line, #003f8e selection
    "tomorrow-blue": dict(
        bg=("#002451", "#001a3d"),
        glows=[("#003f8e", 0.85, 640, 1240, 1150), ("#00346e", 0.95, 1900, 260, 950)],
        rings=["#bbdaff", "#99ffff", "#ebbbff", "#ffc58f"], ring_opacity=0.36,
        mark=("#2f6bb5", "#ebbbff", "#99ffff"), mark_opacity=0.92),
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
    for i in range(FIRST_RING, RINGS + 1):
        r = 70 * i ** 1.15
        op = max(0.05, t["ring_opacity"] * (1 - (i - 1) / RINGS) ** 1.3)
        w = 3 if i < 9 else 2
        c = t["rings"][i % len(t["rings"])]
        out.append(f'<circle cx="{CX}" cy="{CY}" r="{r:.0f}" fill="none" stroke="{c}" '
                   f'stroke-width="{w}" opacity="{op:.3f}"/>')
    # the mark, drawn above the rings, centred on the ripple centre
    k = MARK_SCALE
    out.append(f'<g transform="translate({CX - 256 * k:.1f},{CY - 296 * k:.1f}) scale({k})" '
               f'stroke-linejoin="round" stroke-width="22" opacity="{t["mark_opacity"]}">')
    for (cy, hh), colour in zip(MARK_LAYERS, t["mark"]):
        out.append(f'<polygon points="256,{cy - hh} 440,{cy} 256,{cy + hh} 72,{cy}" '
                   f'fill="{colour}" stroke="{colour}"/>')
    cy = MARK_LAYERS[-1][0]
    out.append(f'<polygon points="256,{cy - 34} 332,{cy} 256,{cy + 34} 180,{cy}" '
               f'fill="{t["bg"][0]}" fill-opacity="0.5" stroke="none"/>')
    out.append('</g>')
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
