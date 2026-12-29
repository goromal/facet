"""Recolor the system's GTK theme for facet's color themes.

Usage: recolor.py THEME_DIR OUT_DIR    (needs Pillow)

THEME_DIR is the Nordic theme. For every palette in shell/themes.json except cyan,
whose windows keep the original, this writes OUT_DIR/Facet-NAME: the same theme with
its slate surfaces and teal accent moved to the palette's hue. Surfaces keep their order
from dark to light but get much darker, with near-black title bars, and only a hint of
the hue: on lighter or more colorful ones, green and red look washed out. Colors that carry a meaning (warnings, tags) are left alone,
except that red ones turn amber where red is the accent.
"""
import colorsys
import functools
import json
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PALETTES = os.path.join(HERE, "..", "shell", "themes.json")

COLOR = re.compile(r"#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b|rgba?\(\s*\d+\s*,\s*\d+\s*,\s*\d+")
# Colors are replaced in declarations only: "#add" can also be a selector. Named
# palettes in capitals (STRAWBERRY_100, ...) are for tags and stay.
DECLARATIONS = re.compile(r"\{[^{}]*\}|^@define-color [a-z][^;]*;", re.M)

# Lightness of surfaces and text: Nordic's, and what it becomes. Title bars are at 0.2,
# sidebars at 0.22, and window backgrounds from 0.28 to 0.32.
LIGHTNESS = [(0, 0), (0.16, 0.035), (0.205, 0.045), (0.22, 0.08), (0.28, 0.115), (0.32, 0.14), (0.45, 0.36), (0.7, 0.7), (1, 1)]


def surface_lightness(l):
    for (x0, y0), (x1, y1) in zip(LIGHTNESS, LIGHTNESS[1:]):
        if l <= x1:
            return y0 + (y1 - y0) * (l - x0) / (x1 - x0)


def hls(hex_color):
    return colorsys.rgb_to_hls(*(int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)))


def recolorer(palette):
    accent, _, _ = hls(palette["accent"])
    red_accent = accent * 360 > 330 or accent * 360 < 20

    @functools.lru_cache(maxsize=None)
    def recolor(r, g, b):
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        degrees = h * 360
        if 160 <= degrees <= 250 and s >= 0.04:
            if degrees >= 205 and s < 0.3:
                h, l, s = accent, surface_lightness(l), s * 0.5
            else:
                # Red looks darker than green, so links need a lighter one to be readable.
                floor = 0.57 if red_accent and l >= 0.5 else 0
                h, s, l = accent, min(s * 1.5, 0.42), max(floor, l * (0.88 if red_accent else 0.85))
        elif red_accent and s >= 0.25 and (degrees >= 335 or degrees <= 20):
            h, s = 38 / 360, min(1, s * 1.4)
        else:
            return r, g, b
        return tuple(round(c * 255) for c in colorsys.hls_to_rgb(h, l, s))

    return recolor


def recolor_text(text, recolor):
    def color(match):
        token = match.group()
        if token[0] == "#":
            digits = token[1:] if len(token) == 7 else "".join(2 * d for d in token[1:])
            return "#%02x%02x%02x" % recolor(*bytes.fromhex(digits))
        name, values = token.split("(")
        return f"{name}({', '.join(map(str, recolor(*map(int, values.split(',')))))}"

    return COLOR.sub(color, text)


def recolor_image(source, target, recolor):
    image = Image.open(source).convert("RGBA")
    image.putdata([(*recolor(*pixel[:3]), pixel[3]) for pixel in image.getdata()])
    image.save(target)


def build(source, target, palette):
    recolor = recolorer(palette)
    assets = set()
    for version in ("gtk-3.0", "gtk-4.0"):
        os.makedirs(os.path.join(target, version))
        for name in ("gtk.css", "gtk-dark.css"):
            with open(os.path.join(source, version, name)) as f:
                css = f.read()
            assets.update(re.findall(r'url\("\.\./assets/([^"]+)"\)', css))
            with open(os.path.join(target, version, name), "w") as f:
                f.write(DECLARATIONS.sub(lambda m: recolor_text(m.group(), recolor), css))
    os.makedirs(os.path.join(target, "assets"))
    for name in sorted(assets):
        old, new = os.path.join(source, "assets", name), os.path.join(target, "assets", name)
        if not os.path.exists(old):
            continue  # Nordic refers to a few images it doesn't ship.
        if name.endswith(".svg"):
            with open(old) as f, open(new, "w") as g:
                g.write(recolor_text(f.read(), recolor))
        else:
            recolor_image(old, new, recolor)
    with open(os.path.join(target, "index.theme"), "w") as f:
        name = os.path.basename(target)
        f.write(f"[Desktop Entry]\nType=X-GNOME-Metatheme\nName={name}\n\n[X-GNOME-Metatheme]\nGtkTheme={name}\n")


def main(source, out_dir):
    with open(PALETTES) as f:
        palettes = json.load(f)
    for name, palette in palettes.items():
        if name != "cyan":
            build(source, os.path.join(out_dir, f"Facet-{name}"), palette)


if __name__ == "__main__":
    main(*sys.argv[1:])
