"""Draws the player, target and focus unit frames as separate parts, so each can resize
on its own. Target and focus use the player's bar box, mirrored, with a round ring.

All geometry is in interface units on the stock 198x71 player art (x right, y down).
Shapes are distance fields, so edges are smooth at any drawing resolution.
Colours and fall-offs were measured from the stock art.
"""
import numpy as np
from PIL import Image

SCALE = 2          # texture pixels per interface unit
SUPER = 4          # samples per texture pixel, each way

# Ring: a circle whose lower right quarter is squared off.
CX, CY, OUTER, INNER = 36.75, 34.6, 31.35, 27.75
RING_BOX = (0.0, -2.0, 76.0, 74.0)          # left, top, right, bottom held by the ring texture

# Bar borders.
LINE_TOP, LINE_MID, LINE_BOTTOM, LINE_RIGHT = 25.5, 46.5, 57.5, 192.5
CHAMFER = 3.2
STRIP_TOP = 12.5                            # the dark strip behind the name
BOX_BOX = (0.0, 0.0, 200.0, 72.0)

# Gold by angle (degrees, 0 = right, 90 = down).
GOLD = [(0, (160, 125, 50)), (80, (174, 139, 56)), (100, (151, 116, 45)), (120, (145, 110, 44)),
        (140, (153, 117, 46)), (160, (166, 130, 49)), (180, (189, 153, 62)), (200, (215, 185, 85)),
        (220, (232, 205, 100)), (240, (222, 194, 90)), (260, (203, 170, 73)), (280, (176, 140, 55)),
        (300, (159, 124, 47)), (320, (147, 111, 44)), (340, (146, 110, 44)), (360, (160, 125, 50))]
CORNER = (252, 224, 112)
# The target and focus ring: a plain circle, centred in its own box.
TARGET_OUTER, TARGET_INNER = 30.1, 26.9
TARGET_BOX = (-38.0, -38.0, 38.0, 38.0)
TARGET_GOLD = [(0, (186, 152, 54)), (20, (212, 177, 71)), (40, (228, 196, 86)), (60, (218, 182, 77)),
               (80, (186, 155, 54)), (100, (155, 115, 46)), (120, (135, 105, 37)), (140, (146, 113, 39)),
               (160, (169, 131, 46)), (180, (183, 145, 52)), (200, (209, 175, 66)), (220, (218, 186, 77)),
               (240, (211, 179, 70)), (260, (190, 154, 55)), (280, (167, 127, 47)), (300, (149, 113, 39)),
               (320, (141, 110, 38)), (340, (153, 117, 46)), (360, (186, 152, 54))]
# Metal along the length of a line.
METAL = [(36, (118, 110, 99)), (70, (150, 140, 128)), (90, (190, 182, 168)), (110, (210, 206, 192)),
         (130, (188, 183, 170)), (150, (163, 153, 139)), (180, (140, 131, 120)), (193, (122, 114, 105))]


def grid(box, scale):
    left, top, right, bottom = box
    step = 1.0 / (scale * SUPER)
    xs = left + (np.arange(int(round((right - left) * scale * SUPER))) + .5) * step
    ys = top + (np.arange(int(round((bottom - top) * scale * SUPER))) + .5) * step
    return np.meshgrid(xs, ys)


class Canvas:
    """Straight-alpha painting at the supersampled size."""

    def __init__(self, shape):
        self.rgb = np.zeros(shape + (3,))
        self.a = np.zeros(shape)

    def paint(self, colour, alpha):
        alpha = np.clip(alpha, 0, 1)
        colour = np.broadcast_to(np.asarray(colour, float), self.rgb.shape)
        out = alpha + self.a * (1 - alpha)
        mix = colour * alpha[..., None] + self.rgb * (self.a * (1 - alpha))[..., None]
        self.rgb = np.where(out[..., None] > 0, mix / np.maximum(out, 1e-9)[..., None], self.rgb)
        self.a = out

    def image(self):
        h, w = self.a.shape
        pm = np.dstack([self.rgb * self.a[..., None], self.a * 255.0])
        pm = pm.reshape(h // SUPER, SUPER, w // SUPER, SUPER, 4).mean(axis=(1, 3))
        a = pm[..., 3]
        rgb = np.where(a[..., None] > 0, pm[..., :3] / np.maximum(a / 255.0, 1e-9)[..., None], 0)
        return Image.fromarray(np.clip(np.dstack([rgb, a]) + .5, 0, 255).astype(np.uint8), "RGBA")


def ramp(stops, value):
    keys = [k for k, _ in stops]
    return np.dstack([np.interp(value, keys, [c[i] for _, c in stops]) for i in range(3)])


def fall(distance, points):
    """Opacity (0-255 in points) falling off with distance."""
    return np.interp(distance, [d for d, _ in points], [a / 255.0 for _, a in points])


def ring_distance(x, y, radius):
    """Signed distance to the squared-off circle: negative inside."""
    dx, dy = x - CX, y - CY
    circle = np.hypot(dx, dy) - radius
    qx, qy = dx - radius, dy - radius
    square_outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    square = np.where((qx <= 0) & (qy <= 0), np.maximum(qx, qy), square_outside)
    return np.where((dx > 0) & (dy > 0), square, circle)


def gold(x, y):
    dx, dy = x - CX, y - CY
    angle = np.degrees(np.arctan2(dy, dx)) % 360
    colour = ramp(GOLD, angle)
    # The squared quarter brightens towards its corner.
    corner = np.clip(np.minimum(dx, dy) / OUTER, 0, 1) ** 1.2
    along = np.clip(np.maximum(dx, dy) / OUTER, 0, 1) ** 2
    quarter = (dx > 0) & (dy > 0)
    side = np.where(dx > dy, np.clip(dy / OUTER, 0, 1), np.clip(dx / OUTER, 0, 1))
    start = np.where((dx > dy)[..., None], np.array(GOLD[0][1], float), np.array((174, 139, 56), float))
    lit = start + (np.array(CORNER, float) - start) * (side ** 1.5)[..., None]
    return np.where(quarter[..., None], lit, colour)


def ring_texture(scale=SCALE):
    x, y = grid(RING_BOX, scale)
    outer, inner = ring_distance(x, y, OUTER), ring_distance(x, y, INNER)
    canvas = Canvas(x.shape)
    # Drop shadow outside, and the shaded lip inside, over the edge of the portrait.
    canvas.paint((0, 0, 0), np.where(outer > 0, fall(outer, [(0, 150), (.6, 90), (1.6, 40), (2.6, 14), (3.8, 0)]), 0))
    canvas.paint((6, 4, 2), np.where(inner < 0, fall(-inner, [(0, 200), (1, 130), (2, 75), (3, 38), (4.2, 12), (5.5, 0)]), 0))
    # The squared corner the round portrait does not reach is filled dark.
    corner = (inner < 0) & (x > CX) & (y > CY) & (np.hypot(x - CX, y - CY) > INNER - .6)
    canvas.paint((6, 5, 3), np.where(corner, np.clip((np.hypot(x - CX, y - CY) - INNER + .6) / 1.2, 0, 1) * .93, 0))
    band = (outer <= 0) & (inner >= 0)
    # Bevel across the band: bright just outside the middle, darker at both edges.
    across = np.clip(inner / (OUTER - INNER), 0, 1)
    shade = np.interp(across, [0, .12, .35, .62, .80, 1], [.62, .86, 1.0, 1.14, .98, .72])
    canvas.paint(np.clip(gold(x, y) * shade[..., None], 0, 255), band.astype(float))
    # A thin dark stroke on each edge keeps the ring crisp over any background.
    canvas.paint((22, 16, 5), np.where(np.abs(outer - .25) < .35, .85, 0))
    canvas.paint((22, 16, 5), np.where(np.abs(inner + .25) < .35, .85, 0))
    return canvas.image()


def target_ring_textures(scale=SCALE):
    """The round ring of the target and focus frames, and its glow."""
    x, y = grid(TARGET_BOX, scale)
    radius = np.hypot(x, y)
    outer, inner = radius - TARGET_OUTER, radius - TARGET_INNER
    ring = Canvas(x.shape)
    ring.paint((0, 0, 0), np.where(outer > 0, fall(outer, [(0, 150), (.6, 90), (1.6, 40), (2.6, 14), (3.8, 0)]), 0))
    ring.paint((6, 4, 2), np.where(inner < 0, fall(-inner, [(0, 200), (1, 130), (2, 75), (3, 38), (4.2, 12), (5.5, 0)]), 0))
    across = np.clip(inner / (TARGET_OUTER - TARGET_INNER), 0, 1)
    shade = np.interp(across, [0, .12, .35, .62, .80, 1], [.62, .86, 1.0, 1.12, .98, .72])
    colour = ramp(TARGET_GOLD, np.degrees(np.arctan2(y, x)) % 360)
    ring.paint(np.clip(colour * shade[..., None], 0, 255), ((outer <= 0) & (inner >= 0)).astype(float))
    ring.paint((22, 16, 5), np.where(np.abs(outer - .25) < .35, .85, 0))
    ring.paint((22, 16, 5), np.where(np.abs(inner + .25) < .35, .85, 0))

    glow = Canvas(x.shape)
    glow.paint((255, 255, 255), np.where(outer > 0, fall(outer, [(0, 130), (1, 84), (2.2, 40), (3.8, 10), (5, 0)]), 0))
    glow.paint((255, 255, 255), np.where(inner < 0, fall(-inner, [(0, 105), (1.5, 58), (3.5, 24), (7, 0)]), 0))
    glow.paint((215, 220, 230), np.where((outer <= .3) & (inner >= -.3), .28, 0))
    return ring.image(), glow.image()


def chamfered(x, y, top, right, bottom, cut):
    """Distance to a box open to the left, with its two right corners cut off."""
    r, t, b = x - right, top - y, y - bottom
    return np.maximum.reduce([r, t, b, (r + t + cut) / np.sqrt(2), (r + b + cut) / np.sqrt(2)])


def shadow_texture(scale=SCALE):
    """Everything that belongs under the portrait and bars: name strip, backing, drop shadow."""
    x, y = grid(BOX_BOX, scale)
    canvas = Canvas(x.shape)
    box = chamfered(x, y, LINE_TOP, LINE_RIGHT, LINE_BOTTOM, CHAMFER)
    strip = chamfered(x, y, STRIP_TOP, LINE_RIGHT + .6, LINE_TOP, CHAMFER + 1)
    canvas.paint((0, 0, 0), np.where(strip > 0, fall(strip, [(0, 50), (1, 22), (2.2, 0)]), 0))
    canvas.paint((0, 0, 0), np.where(strip <= 0, fall(-strip, [(0, 96), (.9, 96), (1.2, 74), (99, 74)]), 0))
    canvas.paint((0, 0, 0), np.where(box > 1.4, fall(box, [(1.4, 135), (2.4, 66), (3.4, 28), (4.8, 0)]), 0))
    canvas.paint((16, 15, 14), np.where(box <= -1.4, 137 / 255.0, 0))
    return canvas.image()


def line_texture(scale=SCALE):
    """The metal borders and their dark outlines, drawn over the bars."""
    x, y = grid(BOX_BOX, scale)
    canvas = Canvas(x.shape)
    box = chamfered(x, y, LINE_TOP, LINE_RIGHT, LINE_BOTTOM, CHAMFER)
    middle = np.where(box < 0, np.abs(y - LINE_MID), 99)
    canvas.paint((4, 4, 3), np.where((np.abs(box) < 1.45) | (middle < 1.45), .92, 0))
    metal = ramp(METAL, x)
    # The upright end is evenly lit.
    metal = np.where(((x > LINE_RIGHT - CHAMFER - .5) & (y > LINE_TOP + 1) & (y < LINE_BOTTOM - 1))[..., None],
                     np.array((130, 122, 112), float), metal)
    line = (np.abs(box) < .52) | (middle < .52)
    canvas.paint(metal, line.astype(float))
    return canvas.image()


def glow_textures(scale=SCALE):
    """White glow art, tinted and added on top: one part for the ring, one for the borders."""
    x, y = grid(RING_BOX, scale)
    outer, inner = ring_distance(x, y, OUTER), ring_distance(x, y, INNER)
    ring = Canvas(x.shape)
    ring.paint((255, 255, 255), np.where(outer > 0, fall(outer, [(0, 130), (1, 84), (2.2, 40), (3.8, 10), (5, 0)]), 0))
    ring.paint((255, 255, 255), np.where(inner < 0, fall(-inner, [(0, 105), (1.5, 58), (3.5, 24), (7, 0)]), 0))
    ring.paint((215, 220, 230), np.where((outer <= .3) & (inner >= -.3), .28, 0))

    x, y = grid(BOX_BOX, scale)
    box = chamfered(x, y, LINE_TOP, LINE_RIGHT, LINE_BOTTOM, CHAMFER)
    lines = Canvas(x.shape)
    above = LINE_TOP - y
    lines.paint((255, 255, 255), np.where((above > 0) & (x < LINE_RIGHT),
                                          fall(above, [(0, 108), (2, 70), (5, 34), (9, 11), (13, 0)])
                                          * np.clip((LINE_RIGHT - x) / 3, 0, 1), 0))
    lines.paint((255, 255, 255), np.where(box > 0, fall(box, [(0, 84), (1.2, 38), (2.8, 0)]), 0))
    middle = np.where(box < 0, np.abs(y - LINE_MID), 99)
    lines.paint((215, 220, 230), np.where((np.abs(box) < .6) | (middle < .6), .58, 0))
    return ring.image(), lines.image()


def ring_edge(y):
    """The ring's right-hand edge at height y, or None above and below the ring."""
    dy = y - CY
    if abs(dy) > OUTER:
        return None
    if dy >= 0:
        return CX + OUTER
    return CX + float(np.sqrt(OUTER * OUTER - dy * dy))


# The in-game files: name, drawing function. The client wants power-of-two sizes, so each
# part sits in the top left corner; unit_frame_art.lua holds the matching coordinates.
def padded(image):
    def power(n):
        size = 1
        while size < n:
            size *= 2
        return size
    canvas = Image.new("RGBA", (power(image.width), power(image.height)), (0, 0, 0, 0))
    canvas.paste(image, (0, 0))
    return canvas


def white(image):
    """Glow art keeps white behind its transparent texels, so filtering cannot darken edges."""
    data = np.array(padded(image))
    clear = data[..., 3] == 0
    data[clear, :3] = 255
    return Image.fromarray(data, "RGBA")


def export(directory):
    ring_glow, line_glow = glow_textures()
    target_ring, target_glow = target_ring_textures()
    files = {
        "UnitFrameRing": padded(ring_texture()),
        "UnitFrameShadow": padded(shadow_texture()),
        "UnitFrameLines": padded(line_texture()),
        "UnitFrameRingGlow": white(ring_glow),
        "UnitFrameLineGlow": white(line_glow),
        "TargetFrameRing": padded(target_ring),
        "TargetFrameRingGlow": white(target_glow),
    }
    for name, image in files.items():
        image.save("%s/%s.tga" % (directory, name), orientation=-1)
        print(name, image.size)


if __name__ == "__main__":
    import sys
    export(sys.argv[1])
