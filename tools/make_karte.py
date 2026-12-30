"""Malt die Weltkarte (assets/ui/weltkarte.png) und ihre Symbole.

Aufruf (Pillow und numpy müssen installiert sein), mit dem Pfad zum Ninja-Paket:
    python tools/make_karte.py "<Pfad>/Ninja Adventure - Asset Pack"

Ein Feld der Welt (16 Pixel) ist auf der Karte 3 Pixel groß. Die Wiese wird aus der
Szene gelesen, das Dorf aus tools/make_dorf.py. Die Wolken über unbekannten
Gegenden malt erst das Spiel (scenes/ui/map_panel.gd).
"""
import base64
import math
import os
import random
import re
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

import make_dorf as dorf

PACK = sys.argv[1]
ROOT = dorf.ROOT
SCALE = 3
LEFT, TOP = -40, -32               # linke obere Ecke der Karte in Feldern
W, H = 176 * SCALE, 88 * SCALE     # Größe des Bilds
INK = (44, 38, 48)
rnd = random.Random(3)


def layer(name):
    """Liest eine TileMapLayer aus der Wiesen-Szene: {(x, y): (Quelle, Spalte, Zeile)}"""
    text = open(os.path.join(ROOT, "scenes", "levels", "test_field.tscn"), encoding="utf-8").read()
    part = text[text.index('[node name="%s"' % name):]
    data = base64.b64decode(re.search(r'tile_map_data = PackedByteArray\("([^"]+)"\)', part).group(1))
    cells = {}
    for i in range(2, len(data), 12):
        x, y, source, cx, cy, _alt = struct.unpack("<hhHHHH", data[i:i + 12])
        cells[(x, y)] = (source, cx, cy)
    return cells


def at(wx, wy):
    """Weltpixel → Kartenpixel"""
    return (wx / 16 - LEFT) * SCALE, (wy / 16 - TOP) * SCALE


def noise(scale, seed):
    r = np.random.default_rng(seed)
    g = r.uniform(-1, 1, (H // scale + 3, W // scale + 3))
    ys, xs = np.mgrid[0:H, 0:W] / scale
    y, x = ys.astype(int), xs.astype(int)
    fy, fx = ys - y, xs - x
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (g[y, x] * (1 - fx) + g[y, x + 1] * fx) * (1 - fy) + (g[y + 1, x] * (1 - fx) + g[y + 1, x + 1] * fx) * fy


def tree(img, x, y, kind):
    """Winziger Baum, 7x8, unten Mitte bei x, y."""
    light, dark = {"wiese": ((132, 168, 54), (90, 132, 50)), "wald": ((78, 128, 66), (52, 94, 60)), "welk": ((192, 130, 62), (148, 88, 54)),
                   "schnee": ((226, 234, 240), (150, 172, 190)), "wildnis": ((92, 120, 66), (64, 92, 60))}[kind]
    rows = [".kkkkk.", "klllldk", "klllddk", "klldddk", "kdddddk", ".kkkkk.", "..ktk.."]
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            px, py = int(x) - 3 + i, int(y) - 7 + j
            if c != "." and 0 <= px < W and 0 <= py < H:
                img.putpixel((px, py), {"k": INK, "l": light, "d": dark, "t": (122, 84, 62)}[c])


def house(img, x, y, roof, door=True, size=9):
    """Kleines Haus, unten Mitte bei x, y."""
    d = ImageDraw.Draw(img)
    x, y = int(x), int(y)
    half = size // 2
    d.rectangle([x - half, y - 4, x + half, y], fill=INK)
    d.rectangle([x - half + 1, y - 4, x + half - 1, y - 1], fill=(206, 176, 130))
    for j in range(5):
        d.line([(x - half - 1 + j, y - 5 - j), (x + half + 1 - j, y - 5 - j)], fill=INK)
        if j < 4:
            d.line([(x - half + j, y - 5 - j), (x + half - j, y - 5 - j)], fill=roof if j % 2 else tuple(int(c * 0.82) for c in roof))
    if door:
        d.rectangle([x - 1, y - 3, x + 1, y - 1], fill=INK)


def peak(img, x, y, w, rock, snow):
    d = ImageDraw.Draw(img)
    h = int(w * 0.8)
    d.polygon([(x - w // 2, y), (x, y - h), (x + w // 2, y)], fill=rock, outline=INK)
    d.polygon([(x + 1, y - h + 2), (x + w // 2 - 1, y - 1), (x + w // 8, y - 1), (x, y - h // 2)], fill=tuple(int(c * 0.78) for c in rock))
    if snow:
        s = h // 3
        d.polygon([(x - s // 2 - 1, y - h + s), (x, y - h + 1), (x + s // 2 + 1, y - h + s), (x + 1, y - h + s - 2)], fill=(240, 246, 250))


def cactus(img, x, y):
    for j, row in enumerate(["..kkk..", "..klk..", "kkklkkk", "klkldlk", "klllddk", "kkkldkk", "..kdk.."]):
        for i, c in enumerate(row):
            if c != "." and 0 <= x - 3 + i < W and 0 <= y - 7 + j < H:
                img.putpixel((x - 3 + i, y - 7 + j), {"k": INK, "l": (112, 152, 74), "d": (78, 116, 66)}[c])


def terrain():
    """Grundfarben: Wiese, Dorf und die noch unbekannte Wildnis ringsum."""
    ys, xs = np.mgrid[0:H, 0:W]
    fx, fy = xs / SCALE + LEFT, ys / SCALE + TOP     # Felder
    wob = noise(14, 1) * 2.2 + noise(5, 2) * 0.7
    out = np.zeros((H, W, 3), np.uint8)
    out[:] = (104, 132, 68)                            # Wildnis
    north = fy + wob * 1.5 < -13
    out[north] = (198, 210, 218)                       # Schnee im Norden
    south = fy + wob * 1.5 > 39
    out[south] = (214, 182, 118)                       # Sand im Süden
    east = (fx + wob > 107) & ~north & ~south
    out[east] = (134, 104, 98)                         # karge Erde im Osten
    west = (fx + wob < -19) & ~north
    out[west] = (88, 142, 170)                         # Wasser im Westen
    shore = (fx + wob < -18) & (fx + wob >= -19) & ~north
    out[shore] = (226, 206, 150)
    waves = west & ((ys.astype(int) % 7 == 0) & (noise(6, 8) > 0.25))
    out[waves] = (138, 186, 206)
    meadow = (fx > -16.5) & (fx < 40) & (fy > -0.5) & (fy < 24.5)
    out[meadow] = (173, 188, 58)
    village = (fx + wob * 0.6 >= 41.5) & (fx < 100.5) & (fy > -6.5) & (fy < 30.5)
    out[village] = (116, 163, 52)
    spots = (noise(5, 3) > 0.55) & ~west
    for area, color in ((meadow, (160, 176, 52)), (village, (104, 150, 56)), (north, (184, 198, 210)), (south, (202, 168, 104)), (east, (120, 92, 90))):
        out[area & spots] = color
    return out


def main():
    out = terrain()
    ground, objects = layer("Boden"), layer("Objekte")
    clay = {(x, y) for (x, y), (_s, cx, cy) in ground.items() if not (cy == 12 and cx <= 4) and not (cy == 11 and cx in (2, 3))}
    path = np.zeros((H, W), bool)
    for x, y in clay:
        l, t = (x - LEFT) * SCALE, (y - TOP) * SCALE
        path[t:t + SCALE, l:l + SCALE] = True
    ys, xs = np.mgrid[0:H, 0:W]
    wx, wy = (xs / SCALE + LEFT) * 16 + 2.6, (ys / SCALE + TOP) * 16 + 2.6
    for points, half in dorf.PATHS:
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            dx, dy = x2 - x1, y2 - y1
            t = np.clip(((wx - x1) * dx + (wy - y1) * dy) / (dx * dx + dy * dy), 0, 1)
            path |= np.hypot(wx - x1 - t * dx, wy - y1 - t * dy) < max(half, 11)
    rim = path.copy()
    rim[1:], rim[:-1] = rim[1:] | path[:-1], rim[:-1] | path[1:]
    rim[:, 1:], rim[:, :-1] = rim[:, 1:] | path[:, :-1], rim[:, :-1] | path[:, 1:]
    out[rim & ~path] = (126, 104, 66)
    out[path] = (222, 188, 130)

    def oval(cx, cy, rx, ry, color, wob):
        inside = np.hypot((wx - cx) / rx, (wy - cy) / ry) + noise(6, 9) * wob < 1
        out[inside] = color
        return inside

    oval(958, 2, 88, 48, (146, 142, 112), 0.2)
    soil = oval(946, 376, 108, 56, (150, 106, 72), 0.12)
    out[soil & (ys % 3 == 0)] = (124, 86, 62)
    oval(1404, 366, 112, 64, (82, 116, 70), 0.2)
    oval(1330, 404, 34, 18, (96, 152, 158), 0.1)
    square = oval(*dorf.SQUARE, (196, 180, 146), 0.1)
    out[square & ((xs + ys * 2) % 4 == 0)] = (168, 150, 122)
    img = Image.fromarray(out)

    things = []  # (y, Zeichenfunktion)
    for (x, y), (source, cx, cy) in objects.items():
        trunk = source == 0 and ((cx, cy) in ((4, 7), (4, 10)) or (cx, cy) in ((0, 8), (2, 8), (0, 11), (2, 11)))
        if trunk:
            px, py = (x + 1 - LEFT) * SCALE, (y + 1 - TOP) * SCALE
            things.append((py, lambda px=px, py=py: tree(img, px, py, "wiese")))
    cells = dorf.blocked_cells()
    for j, row in enumerate(cells):
        for i, shut in enumerate(row):
            if shut and (i + j) % 2 == 0:
                px, py = (40 + i + 0.5 - LEFT) * SCALE + rnd.choice([-1, 0, 1]), (j - 6 + 1 - TOP) * SCALE + rnd.choice([0, 1])
                kind = "welk" if dorf.noise_at(640 + i * 16, -96 + j * 16) > 0.35 and rnd.random() < 0.6 else "wald"
                things.append((py, lambda px=px, py=py, kind=kind: tree(img, px, py, kind)))
    # Wildnis ringsum: Wald, im Norden Berge, im Süden Dünen und Kakteen, im Osten Felsen
    for _ in range(900):
        fx, fy = rnd.uniform(LEFT, LEFT + W / SCALE), rnd.uniform(TOP, TOP + H / SCALE)
        if -17 < fx < 101 and -7 < fy < 31 and not (fx < 41 and (fy < -1 or fy > 25)):
            continue
        px, py = int((fx - LEFT) * SCALE), int((fy - TOP) * SCALE)
        color = tuple(out[min(py, H - 1), min(px, W - 1)])
        if color in ((198, 210, 218), (184, 198, 210)):
            if rnd.random() < 0.28:
                w = rnd.randint(14, 30)
                things.append((py, lambda px=px, py=py, w=w: peak(img, px, py, w, (126, 138, 150), True)))
            else:
                things.append((py, lambda px=px, py=py: tree(img, px, py, "schnee")))
        elif color in ((134, 104, 98), (120, 92, 90)):
            if rnd.random() < 0.3:
                w = rnd.randint(10, 20)
                things.append((py, lambda px=px, py=py, w=w: peak(img, px, py, w, (150, 92, 78), False)))
        elif color in ((214, 182, 118), (202, 168, 104)) and rnd.random() < 0.3:
            things.append((py, lambda px=px, py=py: cactus(img, px, py)))
        elif color in ((104, 132, 68),):
            things.append((py, lambda px=px, py=py: tree(img, px, py, "wildnis")))
    roofs = {"haus_gruen": (122, 132, 62), "haus_hell": (150, 104, 72), "haus_lehm": (186, 160, 112), "ruine_kreuz": (222, 118, 62), "huette": (158, 160, 58)}
    for name, x, y, _d in dorf.PROPS:
        px, py = at(x, y)
        if name in roofs:
            things.append((py, lambda px=px, py=py, name=name: house(img, px, py, roofs[name])))
        elif name in ("riesenstumpf", "stelzenhaus"):
            things.append((py, lambda px=px, py=py: ImageDraw.Draw(img).rectangle([px - 2, py - 7, px + 2, py], fill=(206, 120, 66), outline=INK)))
    for x, y in dorf.CROSSES[::2]:
        px, py = map(int, at(x, y))
        things.append((py, lambda px=px, py=py: ImageDraw.Draw(img).line([(px, py - 4), (px, py)], fill=INK) or ImageDraw.Draw(img).line([(px - 1, py - 3), (px + 1, py - 3)], fill=INK)))
    for _y, draw in sorted(things, key=lambda e: e[0]):
        draw()
    img.save(os.path.join(ROOT, "assets", "ui", "weltkarte.png"))
    icons()


def icons():
    """Symbole für die Orte, 16x16, in einer Reihe. Reihenfolge wie in core/weltkarte.gd."""
    world = Image.open(os.path.join(PACK, "Backgrounds", "Tilesets", "TilesetWorldMap.png")).convert("RGBA")
    cut = lambda c, r: world.crop((c * 16, r * 16, c * 16 + 16, r * 16 + 16))
    manor = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(manor)
    d.polygon([(0, 11), (7, 0), (8, 0), (15, 11)], fill=(128, 74, 60), outline=INK)
    for i in range(2, 11, 3):
        d.line([(7 - i * 0.6, i + 1), (8 + i * 0.6, i + 1)], fill=(160, 98, 72))
    d.rectangle([2, 10, 13, 15], fill=(178, 128, 88), outline=INK)
    d.rectangle([6, 11, 9, 15], fill=INK)
    strip = [cut(20, 9), cut(15, 13), cut(15, 10), manor]
    fire = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(fire)
    d.polygon([(8, 2), (12, 9), (10, 13), (5, 13), (3, 9)], fill=(240, 140, 50), outline=INK)
    d.polygon([(8, 6), (10, 10), (8, 12), (6, 10)], fill=(255, 224, 110))
    d.line([(2, 15), (13, 12)], fill=INK)
    d.line([(2, 12), (13, 15)], fill=INK)
    anvil = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(anvil)
    d.polygon([(1, 4), (14, 4), (14, 7), (10, 8), (10, 11), (13, 13), (13, 14), (3, 14), (3, 13), (6, 11), (6, 8), (3, 7)], fill=(140, 150, 168), outline=INK)
    d.line([(3, 5), (13, 5)], fill=(220, 228, 236))
    strip += [fire, anvil]
    # Gesichter der Endgegner
    strip += [cut(24, 19), cut(24, 20), cut(27, 22)]
    out = Image.new("RGBA", (16 * len(strip), 16), (0, 0, 0, 0))
    for i, icon in enumerate(strip):
        out.alpha_composite(icon, (i * 16, 0))
    out.save(os.path.join(ROOT, "assets", "ui", "karten_symbole.png"))

    cloud = Image.new("RGBA", (46, 26), (0, 0, 0, 0))
    puffs = [(12, 16, 9), (23, 11, 10), (34, 15, 9), (22, 18, 8), (7, 19, 6), (39, 19, 6)]
    for grow, color in ((0, (150, 160, 196, 255)), (-1, (226, 230, 246, 255))):
        for x, y, r in puffs:
            ImageDraw.Draw(cloud).ellipse([x - r - grow, y - r - grow, x + r + grow, y + r + grow], fill=color)
    for x, y, r in puffs:
        ImageDraw.Draw(cloud).ellipse([x - r + 2, y - r + 2, x + r - 4, y + r - 5], fill=(250, 251, 255, 255))
    cloud.save(os.path.join(ROOT, "assets", "ui", "karten_wolke.png"))


if __name__ == "__main__":
    main()
