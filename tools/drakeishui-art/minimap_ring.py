"""Draws the minimap ring: a thin silver circle with gold arrows at the four points.

Geometry is in pixels of the 256x256 art it replaces (x right, y down), with the circle
moved to the exact centre so that a turning ring stays on the map. Shapes are distance
fields; colours and the shadow were measured from the replaced art.

Usage: minimap_ring.py ADDON_ASSETS_DIR
modules/minimap.lua draws SPAN of these pixels across BORDER_SIZE = 160 * SPAN / 256.
"""
import numpy as np

from frame_parts import SUPER, Canvas, fall, ramp

SIZE = 512                  # texture pixels
SPAN = 264.0                # art pixels it covers: the old 256 and room around the north arrow
RADIUS = 110.0
HALF_WIDTH = 1.6            # of the metal
SHADOW_SHIFT = 1.8          # down and to the right

# Silver by angle (degrees, 0 = right, 90 = down).
SILVER = [(0, (142, 137, 125)), (20, (160, 157, 145)), (35, (180, 176, 160)), (45, (224, 221, 196)),
          (50, (240, 242, 228)), (60, (188, 186, 166)), (72, (150, 148, 133)), (90, (142, 135, 122)),
          (110, (135, 132, 126)), (130, (121, 120, 113)), (150, (128, 127, 120)), (175, (140, 133, 119)),
          (190, (162, 160, 147)), (205, (180, 177, 160)), (218, (232, 234, 216)), (225, (248, 248, 232)),
          (232, (206, 205, 183)), (250, (160, 159, 150)), (270, (150, 147, 138)), (290, (142, 139, 128)),
          (320, (122, 123, 119)), (340, (127, 123, 113)), (360, (142, 137, 125))]

# Arrows: direction (degrees as above), where the outer and inner edges cross the axis,
# the radius their legs stop at, and the colour at the tip.
ARROW = (120.0, 115.4)
ARROWS = [
    (270, 127.0, 122.0, RADIUS - HALF_WIDTH, (250, 230, 106)),     # north is doubled
    (270, ARROW[0], 114.2, RADIUS - 2.2, (246, 224, 98)),
    (0,) + ARROW + (RADIUS - HALF_WIDTH, (240, 202, 82)),
    (90,) + ARROW + (RADIUS - HALF_WIDTH, (236, 196, 78)),
    (180,) + ARROW + (RADIUS - HALF_WIDTH, (242, 204, 82)),
]
GOLD_END = (200, 158, 54)
# The circle stops this far either side of each arrow's axis; the arrow's legs join it.
GAPS = {270: 15.5, 0: 8.0, 90: 8.0, 180: 8.0}


def axes(x, y, direction):
    """Coordinates along an arrow's axis and across it."""
    angle = np.radians(direction)
    along = x * np.cos(angle) + y * np.sin(angle)
    across = y * np.cos(angle) - x * np.sin(angle)
    return along, across


def shapes(x, y):
    """Signed distances to the silver and to the gold, and the gold's colour."""
    radius = np.hypot(x, y)
    silver = np.abs(radius - RADIUS) - HALF_WIDTH
    for direction, half in GAPS.items():
        along, across = axes(x, y, direction)
        silver = np.where(along > 0, np.maximum(silver, half - np.abs(across)), silver)
    gold = np.full(x.shape, 99.0)
    colour = np.zeros(x.shape + (3,))
    for direction, outer, inner, stop, tip in ARROWS:
        along, across = axes(x, y, direction)
        reach = along + np.abs(across)
        distance = np.maximum.reduce([(reach - outer) / np.sqrt(2), (inner - reach) / np.sqrt(2),
                                      stop - radius, 60 - along])
        # Brightest at the tip, deeper along the legs.
        fade = np.clip(np.abs(across) / ((outer - stop) * .75), 0, 1)[..., None]
        shade = np.array(tip, float) + (np.array(GOLD_END, float) - np.array(tip, float)) * fade
        colour = np.where((distance < gold)[..., None], shade, colour)
        gold = np.minimum(gold, distance)
    return silver, gold, colour


def ring_texture(size=SIZE):
    step = SPAN / (size * SUPER)
    line = -SPAN / 2 + (np.arange(size * SUPER) + .5) * step
    x, y = np.meshgrid(line, line)
    canvas = Canvas(x.shape)

    silver, gold, _ = shapes(x - SHADOW_SHIFT, y - SHADOW_SHIFT)
    cast = np.maximum(np.minimum(silver, gold) + HALF_WIDTH, 0)    # from the middle of the metal
    canvas.paint((0, 0, 0), fall(cast, [(0, 155), (1.5, 125), (3, 60), (4.5, 14), (5.5, 0)]))

    silver, gold, gold_colour = shapes(x, y)
    metal = np.minimum(silver, gold)
    # A dark edge on both sides keeps the thin line crisp over any map colour.
    canvas.paint((20, 18, 14), np.where(metal > 0, fall(metal, [(0, 205), (.55, 170), (1.1, 0)]), 0))
    angle = np.degrees(np.arctan2(y, x)) % 360
    is_gold = gold <= silver
    colour = np.where(is_gold[..., None], gold_colour, ramp(SILVER, angle))
    # Rounded across its width: full brightness along the middle, darker at the edges.
    depth = np.clip(-metal / HALF_WIDTH, 0, 1)
    shade = np.interp(depth, [0, .3, .65, 1], [.66, .86, 1.0, 1.02])
    canvas.paint(np.clip(colour * shade[..., None], 0, 255), (metal <= 0).astype(float))
    return canvas.image()


if __name__ == "__main__":
    import sys
    image = ring_texture()
    image.save(sys.argv[1] + "/MinimapRing.tga", orientation=-1)
    print("MinimapRing", image.size, "drawn area", image.split()[3].getbbox())
