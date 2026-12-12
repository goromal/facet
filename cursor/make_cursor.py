"""Build the facet cursor theme: the pointer is an arrowhead split along its axis into
two right triangles with a thin gap between them, the left one white and the right
one cyan, both outlined in black so the cursor stands out on any background.

Usage: make_cursor.py OUT_DIR    (needs Pillow and xcursorgen on PATH)
Writes OUT_DIR/Facet-cursors/{index.theme,cursors/...}. Shapes other than the
pointer are inherited from Adwaita.
"""
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw

THEME = "Facet-cursors"
WHITE = (255, 255, 255, 255)
CYAN = (0, 229, 255, 255)  # Theme.accent
BLACK = (0, 0, 0, 255)

# Geometry on a 32 px design grid. The tip is the hotspot; the left edge runs
# straight down and the right edge at 45 degrees, so the arrow's axis is 22.5
# degrees off vertical and the two halves are mirror-image right triangles whose
# right angles meet on the axis.
TIP = (3.0, 3.0)
LEG = 24.0
GAP = 1.1
OUTLINE = 1.2

AXIS = (math.sin(math.radians(22.5)), math.cos(math.radians(22.5)))
NORMAL = (AXIS[1], -AXIS[0])  # perpendicular to the axis, toward the right half


def add(p, q, k=1.0):
    return (p[0] + k * q[0], p[1] + k * q[1])


def halves():
    left_wing = add(TIP, (0.0, 1.0), LEG)
    right_wing = add(TIP, (math.sqrt(0.5), math.sqrt(0.5)), LEG)
    notch = add(TIP, AXIS, LEG * math.cos(math.radians(22.5)))
    left = [add(p, NORMAL, -GAP / 2) for p in (TIP, left_wing, notch)]
    right = [add(p, NORMAL, GAP / 2) for p in (TIP, right_wing, notch)]
    return left, right


def render(size, supersample=8):
    k = size / 32 * supersample
    image = Image.new("RGBA", (size * supersample, size * supersample), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    width = max(1, round(OUTLINE * k))
    left, right = halves()
    for points, fill in ((left, WHITE), (right, CYAN)):
        scaled = [(x * k, y * k) for x, y in points]
        draw.polygon(scaled, fill=fill, outline=BLACK, width=width)
    return image.resize((size, size), Image.LANCZOS)


def main(out_dir):
    theme = os.path.join(out_dir, THEME)
    cursors = os.path.join(theme, "cursors")
    work = os.path.join(theme, "src")
    os.makedirs(cursors, exist_ok=True)
    os.makedirs(work, exist_ok=True)

    config = []
    for size in (24, 32, 48, 64, 96):
        path = os.path.join(work, f"pointer-{size}.png")
        render(size).save(path)
        hot = round(TIP[0] * size / 32)
        config.append(f"{size} {hot} {hot} {path}")
    config_path = os.path.join(work, "pointer.cfg")
    with open(config_path, "w") as f:
        f.write("\n".join(config) + "\n")

    subprocess.run(["xcursorgen", config_path, os.path.join(cursors, "default")], check=True)
    # Names apps and toolkits use for the ordinary pointer.
    for alias in ("left_ptr", "arrow", "top_left_arrow", "left_arrow"):
        os.symlink("default", os.path.join(cursors, alias))

    with open(os.path.join(theme, "index.theme"), "w") as f:
        f.write(f"[Icon Theme]\nName={THEME}\nComment=facet pointer; other shapes from Adwaita\nInherits=Adwaita\n")

    for name in os.listdir(work):
        os.remove(os.path.join(work, name))
    os.rmdir(work)


if __name__ == "__main__":
    main(sys.argv[1])
