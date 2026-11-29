"""Side-by-side preview: the current player frame art against the redrawn parts.

Usage: preview_player.py ADDON_DIR CURRENT_RECTS NEW_RECTS PORTRAIT_SCREENSHOT OUT_DIR
Both rectangle files list what the addon code itself sets for each case; the new art is
read from the texture files in the addon.
Textures are point-sampled with bilinear filtering and no mipmaps, as the game does.
"""
import struct
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ADDON, RECTS, NEW_RECTS, SHOT, OUT = sys.argv[1:6]
PX = 0.8299999833107 * 1362 / 768      # screen pixels per unit at the player's settings
TEXTURES = ADDON + "/modules/DragonflightUI/Textures/"


def load(path):
    data = open(path, "rb").read()
    if path.endswith(".blp") and data[8] == 3:
        w, h = struct.unpack("<II", data[12:20])
        offset = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[offset:offset + w * h * 4], "raw", "BGRA")
    return Image.open(path).convert("RGBA")


old = {"back": load(TEXTURES + "uiunitframe.blp"),
       "front": load(TEXTURES + "UI-HUD-UnitFrame-Player-PortraitOn-BORDER.blp")}
old["flash"] = old["back"]
new = {kind: Image.open(ADDON + "/assets/UnitFrame" + name + ".tga").convert("RGBA") for kind, name in (
    ("shadow", "Shadow"), ("lines", "Lines"), ("lineglow", "LineGlow"), ("ring", "Ring"), ("ringglow", "RingGlow"))}

shot = Image.open(SHOT).convert("RGBA")
face = shot.crop((1476 - 35, 1088 - 35, 1476 + 35, 1088 + 35)).resize((112, 112), Image.BICUBIC)
mask = Image.new("L", (448, 448), 0)
ImageDraw.Draw(mask).ellipse((0, 0, 447, 447), fill=255)
face.putalpha(mask.resize((112, 112), Image.LANCZOS))

bar_dir = TEXTURES + "Unitframe/UI-HUD-UnitFrame-Player-PortraitOn-Bar-"


def tint(image, colour):
    r, g, b, a = image.split()
    channels = [c.point(lambda v, k=k: v * k // 255) for c, k in zip((r, g, b), colour)]
    return Image.merge("RGBA", channels + [a])


health_fill = tint(load(bar_dir + "Health.tga"), (0, 255, 0))
power_fill = load(bar_dir + "Mana.tga")
fonts = {size: ImageFont.truetype(ADDON + "/assets/FRIZQT__.ttf", int(round(size * PX))) for size in (9, 10)}

WIDTH, HEIGHT = 300, 108                # panel size in units
ORIGIN = (6, 12)                        # units added to frame coordinates


class Panel:
    def __init__(self):
        self.image = Image.new("RGBA", (round(WIDTH * PX), round(HEIGHT * PX)), (58, 74, 52, 255))

    def draw(self, texture, x, y, w, h, uv=(0, 1, 0, 1), add=None, alpha=1.0):
        """x, y, w, h in frame units; uv = left, right, top, bottom."""
        x0, y0 = (x + ORIGIN[0]) * PX, (y + ORIGIN[1]) * PX
        x1, y1 = x0 + w * PX, y0 + h * PX
        # Pixels whose centres the quad covers, sampled at those centres.
        px0, py0 = int(-(-(x0 - .5) // 1)), int(-(-(y0 - .5) // 1))
        px1, py1 = int(-(-(x1 - .5) // 1)), int(-(-(y1 - .5) // 1))
        if px1 <= px0 or py1 <= py0:
            return
        tw, th = texture.size
        u0, u1, v0, v1 = uv
        du, dv = (u1 - u0) * tw / (x1 - x0), (v1 - v0) * th / (y1 - y0)
        quad = texture.transform((px1 - px0, py1 - py0), Image.AFFINE,
                                 (du, 0, u0 * tw + (px0 - x0) * du, 0, dv, v0 * th + (py0 - y0) * dv),
                                 Image.BILINEAR)
        layer = Image.new("RGBA", self.image.size, (0, 0, 0, 0))
        layer.paste(quad, (px0, py0))
        if add:
            r, g, b, a = layer.split()
            a = a.point(lambda v: int(v * alpha))
            glow = [ImageChops.multiply(ImageChops.multiply(c, a), Image.new("L", a.size, int(k * 255)))
                    for c, k in zip((r, g, b), add)]
            rgb = ImageChops.add(self.image.convert("RGB"), Image.merge("RGB", glow))
            self.image = rgb.convert("RGBA")
        else:
            self.image.alpha_composite(layer)

    def text(self, x, y, string, size, colour, anchor):
        d = ImageDraw.Draw(self.image)
        d.text(((x + ORIGIN[0]) * PX, (y + ORIGIN[1]) * PX), string, font=fonts[size], fill=colour,
               anchor=anchor, stroke_width=1, stroke_fill=(0, 0, 0, 255))

    def contents(self, portrait, health, power):
        self.draw(face, *portrait)
        self.draw(health_fill, *health)
        self.draw(power_fill, *power)

    def labels(self, health, power):
        hx, hy, hw, hh = health
        self.text(hx, hy - 1, "Hufe", 10, (255, 209, 0, 255), "ld")
        self.text(hx + hw - 5, hy - 1, "80", 10, (255, 209, 0, 255), "rd")
        self.text(hx + hw / 2, hy + hh / 2, "7433 / 7433", 9, (255, 255, 255, 255), "mm")
        self.text(power[0] + power[2] / 2, power[1] + power[3] / 2, "5703 / 5703", 9, (255, 255, 255, 255), "mm")


def read_cases(path):
    cases = []
    for line in open(path):
        f = line.split()
        if f[0] == "CASE":
            cases.append((f[1], []))
        elif f[0] == "R":
            cases[-1][1].append((f[1], [float(v) for v in f[2:]]))
    return cases


def current_panel(name, regions):
    panel = Panel()
    named = {k: v for k, v in regions if k in ("portrait", "health", "power")}
    rect = {k: v[:4] for k, v in named.items()}

    def layer(kind, add=None):
        for k, v in regions:
            if k == kind:
                panel.draw(old[kind], *v[:4], uv=v[4:], add=add)

    layer("back")
    panel.contents(rect["portrait"], rect["health"], rect["power"])
    layer("flash", add=(1, .1, .08))
    layer("front")
    panel.labels(rect["health"], rect["power"])
    return panel.image, rect


def new_panel(name, regions):
    panel = Panel()
    rect = {k: v[:4] for k, v in regions if k in ("portrait", "health", "power")}

    def layer(kind, add=None):
        for k, v in regions:
            if k == kind:
                panel.draw(new[kind], *v[:4], uv=v[4:], add=add)

    layer("shadow")
    panel.contents(rect["portrait"], rect["health"], rect["power"])
    layer("lines")
    layer("lineglow", add=(1, .1, .08))
    layer("ring")
    layer("ringglow", add=(1, .1, .08))
    panel.labels(rect["health"], rect["power"])
    return panel.image


TITLES = {"stock": "Normal size", "longer": "Longer bars", "taller": "Longer and taller",
          "portrait": "Portrait at 150%", "combat": "Longer bars, in combat"}
rows = []
for (name, regions), (other, redrawn) in zip(read_cases(RECTS), read_cases(NEW_RECTS)):
    assert name == other
    before, _ = current_panel(name, regions)
    rows.append((name, before, new_panel(name, redrawn)))


def sheet(factor, path):
    title = ImageFont.truetype(ADDON + "/assets/expressway.ttf", 22 if factor > 1 else 14)
    pw, ph = rows[0][1].size[0] * factor, rows[0][1].size[1] * factor
    head = 44 if factor > 1 else 26
    out = Image.new("RGB", (pw * 2 + 12, (ph + head) * len(rows)), (24, 24, 28))
    d = ImageDraw.Draw(out)
    for i, (name, before, after) in enumerate(rows):
        y = i * (ph + head)
        d.text((8, y + head / 2), TITLES[name] + ": CURRENT", font=title, fill=(230, 160, 150), anchor="lm")
        d.text((pw + 20, y + head / 2), TITLES[name] + ": NEW", font=title, fill=(160, 220, 160), anchor="lm")
        # Nearest-neighbour keeps the screen's actual pixels visible.
        out.paste(before.resize((pw, ph), Image.NEAREST), (0, y + head))
        out.paste(after.resize((pw, ph), Image.NEAREST), (pw + 12, y + head))
    out.save(path)


sheet(3, OUT + "/player_mockup_zoomed.png")
sheet(1, OUT + "/player_mockup_actual_size.png")
print("saved")
