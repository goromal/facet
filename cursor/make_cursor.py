"""Build the facet cursor themes, one per palette in shell/themes.json. The pointer is a minimalist swept-wing shape: an
arrowhead split along its axis into two halves with a thin gap between them, each
wing's outer corner swept back past the inner root like a delta-wing logo. The left
half is white and the right half the palette's accent, both outlined in black so the pointer stands
out on any background.

Usage: make_cursor.py OUT_DIR [BASE_CURSORS_DIR]    (needs Pillow and xcursorgen)

Writes OUT_DIR/Facet-cursors-NAME/{index.theme,cursors/...} for each palette. The other shapes (text,
resize, ...) are copied from BASE_CURSORS_DIR (e.g. Adwaita's cursors) so each theme
is self-contained. Hyprland 0.55 loads a theme and the themes it inherits in
alphabetical order of their paths, so an inherited Adwaita would claim "default"
before the facet theme and replace the pointer.
"""
import json
import math
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageColor, ImageDraw

PALETTES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shell", "themes.json")
WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)

# Geometry on a 32 px design grid, in arrow coordinates: u runs from the tip back
# along the axis, v across it (positive to the right). The tip is the hotspot.
TIP = (3.0, 3.0)
WING_U = 24.0  # how far back the wingtips sit
WING_V = 10.0  # half the wingspan
ROOT_U = 19.0  # where each wing's trailing edge meets the axis (ahead of the tips)
GAP = 1.1
OUTLINE = 1.2

# Tilt the axis so the left wing's leading edge is vertical, as on a classic pointer.
TILT = math.atan2(WING_V, WING_U)
AXIS = (math.sin(TILT), math.cos(TILT))
NORMAL = (math.cos(TILT), -math.sin(TILT))  # toward the right wing

POINTER_NAMES = ("default", "left_ptr", "arrow", "top_left_arrow", "left_arrow")


def at(u, v):
    return (TIP[0] + u * AXIS[0] + v * NORMAL[0], TIP[1] + u * AXIS[1] + v * NORMAL[1])


def halves():
    g = GAP / 2
    left = [at(0, -g), at(WING_U, -WING_V), at(ROOT_U, -g)]
    right = [at(0, g), at(WING_U, WING_V), at(ROOT_U, g)]
    return left, right


def render(size, accent, supersample=8):
    k = size / 32 * supersample
    image = Image.new("RGBA", (size * supersample, size * supersample), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    width = max(1, round(OUTLINE * k))
    left, right = halves()
    for points, fill in ((left, WHITE), (right, accent)):
        draw.polygon([(x * k, y * k) for x, y in points], fill=fill, outline=BLACK, width=width)
    return image.resize((size, size), Image.LANCZOS)


def build(out_dir, name, accent, base=None):
    theme = os.path.join(out_dir, name)
    cursors = os.path.join(theme, "cursors")
    work = os.path.join(theme, "src")
    if base:
        shutil.copytree(base, cursors, symlinks=True)
        # Copies from the Nix store are read-only; the pointer files get replaced.
        os.chmod(cursors, 0o755)
    os.makedirs(cursors, exist_ok=True)
    os.makedirs(work, exist_ok=True)

    config = []
    for size in (24, 32, 48, 64, 96):
        path = os.path.join(work, f"pointer-{size}.png")
        render(size, accent).save(path)
        hot = round(TIP[0] * size / 32)
        config.append(f"{size} {hot} {hot} {path}")
    config_path = os.path.join(work, "pointer.cfg")
    with open(config_path, "w") as f:
        f.write("\n".join(config) + "\n")

    for pointer in POINTER_NAMES:
        target = os.path.join(cursors, pointer)
        if os.path.lexists(target):
            os.remove(target)
    subprocess.run(["xcursorgen", config_path, os.path.join(cursors, "default")], check=True)
    for alias in POINTER_NAMES[1:]:
        os.symlink("default", os.path.join(cursors, alias))

    with open(os.path.join(theme, "index.theme"), "w") as f:
        f.write(f"[Icon Theme]\nName={name}\nComment=facet pointer; other shapes from {'Adwaita' if base else 'none'}\n")

    shutil.rmtree(work)


def main(out_dir, base=None):
    with open(PALETTES) as f:
        palettes = json.load(f)
    for name, palette in palettes.items():
        build(out_dir, f"Facet-cursors-{name}", ImageColor.getcolor(palette["accent"], "RGBA"), base)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
