"""Baut das Gebiet „Verlassenes Dorf“ (scenes/levels/dorf.tscn) mit Boden und Wald.

Aufruf (Pillow und numpy müssen installiert sein):
    python tools/make_dorf.py [Vorschau.png]

Achtung: überschreibt die Szene und die Bilder assets/levels/dorf_*.png.

Alle Angaben sind Pixel in der Welt. Das Dorf schließt rechts an die Wiese an
(die Wiese geht bis x = 624). Begehbar ist nur, was in OFFEN steht, überall sonst
wächst Wald. Der Wald wird in waagerechte Reihen gemalt. So kann die Figur vor und
hinter den Bäumen stehen, und es braucht trotzdem nur wenige Bilder.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")

AREA = (640, -96, 960, 576)        # x, y, Breite, Höhe des Gebiets
LEFT, TOP = 384, -96               # so weit links beginnt das Bild (Waldrand über der Wiese)
W, H = AREA[0] + AREA[2] - LEFT, AREA[3]
MEADOW = (LEFT, 0, 600, 384)       # hier liegt die Wiese, dort bleibt das Bild leer. Die letzten
                                   # 24 Pixel liegen über ihrem Rand, damit der Weg nicht abbricht.
ROW = 12                           # Abstand der Baumreihen

OLIVE, OLIVE_DARK = (173, 188, 58), (168, 161, 41)      # Farben aus dem Kachelset
GREEN, GREEN_DARK = (116, 163, 52), (86, 134, 76)

# Wege: Punkte und halbe Breite
PATHS = [
    ([(540, 176), (700, 176), (760, 168), (830, 180), (900, 178), (1010, 182), (1130, 188), (1240, 182), (1330, 188),
      (1420, 178), (1500, 182), (1620, 180)], 14),
    ([(1004, 180), (998, 120), (984, 60), (962, 14)], 9),
    ([(1070, 186), (1054, 246), (1010, 296), (960, 344)], 9),
    ([(1250, 184), (1290, 136), (1340, 104), (1386, 84)], 10),
    ([(1200, 190), (1236, 256), (1310, 316), (1396, 356)], 9),
    ([(1130, 200), (1134, 270), (1140, 338)], 8),
]
# Begehbare Flächen: Ellipsen (Mitte, Halbmesser)
OPEN = [
    (905, 150, 66, 58), (1000, 180, 60, 50), (1130, 178, 150, 112), (962, 4, 118, 72), (1010, 90, 34, 60),
    (946, 372, 138, 82), (1130, 330, 92, 72), (1392, 60, 132, 112), (1290, 150, 50, 60),
    (1404, 364, 146, 92), (1500, 182, 62, 48),
]
# Schmale Gänge: Linie und halbe Breite. Der letzte ist ein versteckter Pfad.
LANES = [
    ([(620, 176), (760, 172), (860, 180), (920, 178)], 30),
    ([(1240, 182), (1420, 180), (1500, 182)], 34),
    ([(1070, 190), (1010, 296), (960, 344)], 30),
    ([(1200, 190), (1236, 256), (1310, 316)], 30),
    ([(1480, 300), (1530, 262), (1556, 300), (1556, 384)], 12),
]
SQUARE = (1130, 186, 74, 52)
SECRET = (1556, 384, 22, 18)
OPEN.append(SECRET)

rnd = random.Random(26)
np_rnd = np.random.default_rng(26)


# --- Hilfen --------------------------------------------------------------------

def sheet(*parts):
    return Image.open(os.path.join(ASSETS, *parts)).convert("RGBA")


def noise(scale, seed):
    """Weiches Rauschen zwischen -1 und 1."""
    r = np.random.default_rng(seed)
    gh, gw = H // scale + 3, W // scale + 3
    g = r.uniform(-1, 1, (gh, gw))
    ys, xs = np.mgrid[0:H, 0:W] / scale
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = ys - y0, xs - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    top = g[y0, x0] * (1 - fx) + g[y0, x0 + 1] * fx
    low = g[y0 + 1, x0] * (1 - fx) + g[y0 + 1, x0 + 1] * fx
    return top * (1 - fy) + low * fy


YS, XS = np.mgrid[0:H, 0:W]
WX, WY = XS + LEFT + 0.5, YS + TOP + 0.5


def line_distance(points):
    best = np.full((H, W), 1e9)
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        dx, dy = x2 - x1, y2 - y1
        t = np.clip(((WX - x1) * dx + (WY - y1) * dy) / (dx * dx + dy * dy), 0, 1)
        best = np.minimum(best, np.hypot(WX - x1 - t * dx, WY - y1 - t * dy))
    return best


def ellipse(cx, cy, rx, ry):
    """Unter 1 = innen."""
    return np.hypot((WX - cx) / rx, (WY - cy) / ry)


def blades(depth, seed):
    """Zackiger Rand wie bei den Graskacheln: pro Halm (2 Pixel breit) verschieden tief."""
    r = np.random.default_rng(seed)
    a = np.repeat(np.repeat(r.uniform(0, 1, (H // 3 + 1, W // 2 + 1)), 3, 0), 2, 1)[:H, :W]
    return a * depth


# --- Boden -----------------------------------------------------------------------

def ground():
    floor = np.asarray(sheet("tilesets", "floor.png"))
    tile = lambda cx, cy: np.tile(floor[cy * 16:cy * 16 + 16, cx * 16:cx * 16 + 16], (H // 16 + 1, W // 16 + 1, 1))[:H, :W]
    out = np.zeros((H, W, 4), np.uint8)
    out[..., 3] = 255

    # Das olivgrüne Gras der Wiese geht in dunkles Gras über.
    border = 690 + noise(26, 1) * 26 + noise(9, 2) * 7
    edge = WX - border
    dark = edge > 0
    out[..., :3] = np.where(dark[..., None], GREEN, OLIVE)
    out[(edge > -blades(5, 3)) & ~dark, :3] = OLIVE_DARK

    # Trockene und feuchte Stellen, damit das Gras nicht eintönig ist
    patches = noise(34, 4) + noise(13, 5) * 0.45
    dry = (patches > 0.62) & (edge > 60)
    wet = (patches < -0.66) & (edge > 60)
    out[dry, :3] = (133, 160, 52)
    out[wet, :3] = (94, 146, 56)

    # Grasbüschel aus dem Kachelset
    for _ in range(560):
        olive = rnd.random() < 0.25
        cx = rnd.choice([1, 2, 3, 4]) + (0 if olive else 11)
        piece = floor[12 * 16:13 * 16, cx * 16:cx * 16 + 16]
        x, y = rnd.randrange(0, W - 16), rnd.randrange(0, H - 16)
        is_dark = bool(dark[y + 8, x + 8])
        if is_dark == olive:
            continue
        strokes = np.any(piece[..., :3] != floor[12 * 16, (0 if olive else 11) * 16, :3], axis=2)
        out[y:y + 16, x:x + 16][strokes] = piece[strokes]

    # Wege: erst Terrakotta wie auf der Wiese, im Dorf dunkle Erde
    distance = np.full((H, W), 1e9)
    for points, half in PATHS:
        distance = np.minimum(distance, line_distance(points) - half)
    distance += noise(11, 6) * 2.6 + noise(40, 7) * 3.0 * (WX > 720)
    overgrown = noise(17, 8) > 0.5
    path = (distance < 0) & ~(overgrown & (distance > -8) & (WX > 800))
    clay = WX < 716 + noise(8, 9) * 12
    earth = np.where(clay[..., None], tile(1, 8), tile(12, 8))
    out[path] = earth[path]
    fringe = path & (distance > -1.2 - blades(3.6, 10))
    out[fringe, :3] = np.where(dark[fringe][:, None], GREEN_DARK, OLIVE_DARK)

    paved(out)
    field(out)
    graves(out)
    garden(out)
    decals(out)
    out[(WX > MEADOW[0]) & (WX < MEADOW[2]) & (WY > MEADOW[1]) & (WY < MEADOW[3])] = 0
    return out


def paved(out):
    """Der alte Dorfplatz: Pflastersteine mit Moos in den Fugen, viele fehlen schon."""
    cx, cy, rx, ry = SQUARE
    stones = []
    y = cy - ry - 8
    while y < cy + ry + 8:
        x = cx - rx - 8 + rnd.uniform(0, 6)
        while x < cx + rx + 8:
            stones.append((x + rnd.uniform(-1.5, 1.5), y + rnd.uniform(-1.2, 1.2)))
            x += rnd.uniform(9, 13)
        y += 8
    px, py = np.array(stones).T
    x0, x1, y0, y1 = int(cx - rx - 8 - LEFT), int(cx + rx + 8 - LEFT), int(cy - ry - 8 - TOP), int(cy + ry + 8 - TOP)
    wx, wy = WX[y0:y1, x0:x1], WY[y0:y1, x0:x1]
    d = np.hypot((wx[..., None] - px) * 0.8, wy[..., None] - py)
    order = np.argsort(d, axis=2)[..., :2]
    near = np.take_along_axis(d, order, 2)
    stone = order[..., 0]
    inside = np.hypot((px - cx) / rx, (py - cy) / ry)
    kept = np.array([r < 0.72 + rnd.uniform(-0.1, 0.34) and rnd.random() > 0.09 for r in inside])
    tones = [(184, 160, 124), (172, 148, 114), (196, 172, 134), (160, 140, 110)]
    tone = np.array([rnd.choice(tones) for _ in stones])
    moss = np.array([rnd.random() < 0.16 for _ in stones])
    gap = near[..., 1] - near[..., 0]
    area = out[y0:y1, x0:x1]
    on = kept[stone]
    joint = on & (gap < 1.3)
    body = on & ~joint
    area[body, :3] = tone[stone][body]
    light = body & (wy < py[stone] - 1.6) & (gap > 2.4)
    area[light, :3] = np.minimum(tone[stone][light].astype(int) + 20, 255)
    shade = body & (gap < 2.6) & (wy > py[stone] + 1.0)
    area[shade, :3] = (tone[stone][shade] * 0.78).astype(np.uint8)
    mossy = body & moss[stone] & (np.hypot(wx - px[stone] - 2, wy - py[stone] - 1) < 4.2)
    area[mossy, :3] = (126, 150, 70)
    area[joint, :3] = (92, 92, 62)


def field(out):
    """Der verwilderte Acker mit seinen Furchen."""
    cx, cy, rx, ry = 946, 376, 108, 56
    d = ellipse(cx, cy, rx, ry) ** 0.8 + noise(14, 20) * 0.1
    soil = d < 1
    row = (WY + np.sin(WX / 23.0) * 1.6).astype(int) % 11
    color = np.zeros((H, W, 3), np.uint8)
    color[:] = (142, 100, 66)
    color[row < 3] = (112, 78, 56)
    color[row == 3] = (166, 120, 80)
    weeds = noise(12, 21) > 0.42
    soil &= ~weeds
    out[soil, :3] = color[soil]
    rim = soil & (d > 0.93 - blades(0.07, 22))
    out[rim, :3] = GREEN_DARK


def graves(out):
    """Kahle, graue Erde auf dem Friedhof."""
    bare = ellipse(958, 2, 92, 50) + noise(16, 30) * 0.3 + noise(6, 31) * 0.1
    soil = bare < 0.78
    out[soil, :3] = (126, 128, 92)
    out[soil & (bare < 0.6) & (noise(7, 32) > 0.2), :3] = (114, 114, 84)
    out[soil & (bare > 0.74 - blades(0.05, 33)), :3] = GREEN_DARK


def garden(out):
    """Feuchter, dunkler Waldboden im Pilzgarten."""
    d = ellipse(1404, 366, 118, 68) + noise(18, 40) * 0.34 + noise(7, 41) * 0.12
    damp = d < 0.8
    out[damp, :3] = (84, 118, 70)
    out[damp & (noise(9, 42) > 0.3), :3] = (74, 104, 68)
    out[damp & (d > 0.76 - blades(0.06, 43)), :3] = (62, 92, 62)
    water = (ellipse(1330, 404, 34, 17) + noise(10, 44) * 0.2) < 0.9
    shore = (ellipse(1330, 404, 38, 21) + noise(10, 44) * 0.2) < 0.95
    out[shore, :3] = (64, 84, 58)
    out[water, :3] = (72, 124, 120)
    out[water & ((WY.astype(int) % 6 == 0) & (noise(5, 45) > 0.15)), :3] = (124, 176, 160)


def stamp(out, img, x, y):
    """Setzt ein kleines Bild mittig auf den Boden."""
    a = np.asarray(img)
    h, w = a.shape[:2]
    l, t = int(x - w / 2 - LEFT), int(y - h / 2 - TOP)
    if l < 0 or t < 0 or l + w > W or t + h > H:
        return
    solid = a[..., 3] > 100
    out[t:t + h, l:l + w][solid] = a[solid]


def decals(out):
    va = sheet("tilesets", "village_abandoned.png")
    cut = lambda l, t, r=None, b=None: va.crop((l * 16, t * 16, (r or l + 1) * 16, (b or t + 1) * 16))
    leaves = [cut(4, 8), cut(5, 8), cut(4, 11), cut(5, 11)]
    bushes = [cut(4, 5), cut(5, 5)]
    slabs = [cut(7, 3), cut(7, 4), cut(8, 4), cut(10, 4)]
    open_mask = openness() > 6
    spot = lambda: (rnd.uniform(720, 1590), rnd.uniform(-90, 470))

    def free(x, y):
        return 0 <= x - LEFT < W and 0 <= y - TOP < H and open_mask[int(y - TOP), int(x - LEFT)]

    for x, y in [(1004, 100), (994, 78), (980, 46), (1292, 130), (1324, 108), (1062, 224), (1040, 262), (1236, 246), (1266, 282)]:
        stamp(out, rnd.choice(slabs), x + rnd.uniform(-3, 3), y)
    for pieces, count in ((leaves, 46), (bushes, 34)):
        for _ in range(count):
            x, y = spot()
            if free(x, y) and not (abs(x - 946) < 100 and abs(y - 376) < 55 and pieces is bushes):
                stamp(out, rnd.choice(pieces), x, y)
    # Blümchen und winzige Pilze, immer in kleinen Gruppen
    flowers = [(238, 232, 250), (196, 150, 226), (250, 214, 110)]
    for _ in range(44):
        x, y = spot()
        mushrooms = math.hypot((x - 1404) / 150, (y - 366) / 95) < 1
        color = rnd.choice(flowers)
        for _ in range(rnd.randint(3, 7)):
            fx, fy = x + rnd.uniform(-11, 11), y + rnd.uniform(-8, 8)
            if not free(fx, fy) or math.hypot((fx - 1130) / 80, (fy - 186) / 58) < 1 or math.hypot((fx - 1330) / 44, (fy - 404) / 26) < 1:
                continue
            l, t = int(fx - LEFT), int(fy - TOP)
            if mushrooms:
                out[t - 2, l - 1:l + 2, :3] = (206, 62, 62)
                out[t - 1, l - 1:l + 2, :3] = (170, 44, 54)
                out[t - 2, l, :3] = (250, 230, 220)
                out[t:t + 2, l, :3] = (226, 210, 190)
            else:
                out[t, l - 1:l + 2, :3] = color
                out[t - 1:t + 2, l, :3] = color
                out[t, l, :3] = (255, 240, 160)
                out[t + 2, l, :3] = GREEN_DARK


# --- Was ist begehbar? --------------------------------------------------------------

_open = None


def openness():
    """Größer als 0 = begehbar, der Wert ist ungefähr der Abstand zum Wald in Pixeln."""
    global _open
    if _open is None:
        best = np.full((H, W), -1e9)
        for cx, cy, rx, ry in OPEN:
            best = np.maximum(best, (1 - ellipse(cx, cy, rx, ry)) * min(rx, ry))
        for points, half in LANES:
            best = np.maximum(best, half - line_distance(points))
        for points, half in PATHS[1:]:
            best = np.maximum(best, half + 12 - line_distance(points))
        _open = best + noise(22, 50) * 5.0 * (WX > 700)
    return _open


def blocked_cells():
    """Welche 16er-Felder des Gebiets der Wald versperrt."""
    o = openness()
    cells = []
    for cy in range(AREA[3] // 16):
        line = []
        for cx in range(AREA[2] // 16):
            y, x = cy * 16, AREA[0] - LEFT + cx * 16
            line.append(bool(np.mean(o[y:y + 16, x:x + 16] > 0) < 0.5))
        cells.append(line)
    return cells


def rectangles(cells):
    """Fasst gesperrte Felder zu möglichst wenigen Rechtecken zusammen."""
    cells = [list(r) for r in cells]
    found = []
    for y, row in enumerate(cells):
        x = 0
        while x < len(row):
            if not row[x]:
                x += 1
                continue
            x2 = x
            while x2 < len(row) and row[x2]:
                x2 += 1
            y2 = y
            while y2 < len(cells) and all(cells[y2][x:x2]):
                for k in range(x, x2):
                    cells[y2][k] = False
                y2 += 1
            found.append((x, y, x2 - x, y2 - y))
            x = x2
    return found


# --- Wald ---------------------------------------------------------------------------

def trees():
    """Bäume aus dem Kachelset, umgefärbt: Nadelgrün, Moosgrün und welkes Laub."""
    va = sheet("tilesets", "village_abandoned.png")
    base = va.crop((64, 96, 96, 128)), va.crop((64, 144, 96, 176))
    # Krone hell, Krone dunkel, Schatten, Stamm hell, Stamm mittel
    look = lambda light, dark, shade, bark, wood: {
        (173, 188, 58): light, (116, 163, 52): dark, (122, 122, 62): shade, (84, 102, 38): shade,
        (228, 109, 58): bark, (168, 161, 41): bark, (163, 117, 78): wood}
    brown, brown_dark = (142, 92, 66), (112, 74, 60)
    looks = [
        look((84, 136, 66), (56, 102, 62), (48, 70, 56), brown, brown_dark),
        look((70, 120, 68), (46, 88, 62), (40, 62, 54), brown, brown_dark),
        look((104, 146, 62), (72, 112, 56), (58, 78, 50), brown, brown_dark),
        look((196, 134, 62), (158, 92, 54), (104, 70, 54), brown, brown_dark),
    ]
    out = []
    for look in looks:
        for img in base:
            a = np.asarray(img).copy()
            for old, new in look.items():
                a[np.all(a[..., :3] == old, axis=2), :3] = new
            out.append(a)
    return out


def forest(cells):
    """Malt jede Baumreihe in einen eigenen Streifen. Liefert [(y der Reihe, Streifen)]."""
    kinds = trees()
    bw = len(cells[0])

    def closed(x, y):
        cx, cy = int((x - AREA[0]) // 16), int((y - TOP) // 16)
        if MEADOW[1] - 2 <= y <= MEADOW[3] + 8 and x < AREA[0] + 10:
            return False
        if cy < 0 or cy >= len(cells) or cx >= bw or cx < 0:
            return True
        return cells[cy][cx]

    rows = []
    for number, y in enumerate(range(TOP + 4, TOP + H + 30, ROW)):
        strip = np.zeros((34, W, 4), np.uint8)
        x = LEFT - 10 + (number % 2) * 12 + rnd.uniform(0, 6)
        used = False
        while x < LEFT + W + 16:
            if all(closed(px, y - dy) for px in (x - 8, x + 8) for dy in (1, 9)):
                wilt = noise_at(x, y) > 0.35
                kind = rnd.choice([6, 7] if wilt and rnd.random() < 0.6 else [0, 0, 1, 2, 3, 4, 5])
                img = kinds[kind]
                if rnd.random() < 0.5:
                    img = img[:, ::-1]
                l, t = int(round(x)) - 16 - LEFT, rnd.randint(0, 2)
                a, b = max(l, 0), min(l + 32, W)
                if b > a:
                    part = img[:, a - l:b - l]
                    solid = part[..., 3] > 100
                    strip[t:t + 32, a:b][solid] = part[solid]
                    used = True
            x += rnd.uniform(21, 27)
        if used:
            rows.append((y, strip))
    return rows


_wilt = None


def noise_at(x, y):
    global _wilt
    if _wilt is None:
        _wilt = noise(90, 60)
    return _wilt[min(max(int(y - TOP), 0), H - 1), min(max(int(x - LEFT), 0), W - 1)]


# --- Was im Dorf steht -----------------------------------------------------------------

# Bild (assets/props/dorf), x, y (unten Mitte), Tiefe des festen Teils (0 = nur Deko)
PROPS = [
    ("haus_gruen", 1040, 140, 26), ("haus_hell", 1106, 118, 26), ("stelzenhaus", 1196, 122, 22), ("unterstand", 1262, 130, 12),
    ("haus_lehm", 1040, 256, 24), ("ruine_kreuz", 1214, 262, 22), ("huette", 1092, 336, 26),
    ("statue", 1130, 194, 14), ("karren", 1180, 206, 12), ("fass_moos", 1078, 140, 10), ("fass_offen", 1012, 138, 10),
    ("korb", 1134, 116, 8), ("topf", 1226, 128, 6), ("mauer_a", 1152, 92, 10), ("mauer_c", 1262, 226, 10),
    ("brett_a", 1172, 252, 0), ("brett_b", 1070, 262, 0), ("regal_a", 1284, 128, 8), ("schrank_b", 1240, 132, 8),
    # Friedhof
    ("saeule", 964, 74, 8), ("saeule", 1012, 74, 8), ("stein_hoch", 878, 30, 8), ("stein_hoch", 1046, 16, 8), ("statue", 958, -34, 14),
    ("mauer_b", 924, 72, 10), ("mauer_c", 1034, 70, 10),
    # Acker
    ("pfosten_a", 862, 330, 5), ("pfosten_b", 906, 318, 5), ("pfosten_a", 1036, 320, 5), ("pfosten_b", 1064, 352, 5),
    ("pfosten_a", 1058, 404, 5), ("karren", 858, 414, 12),
    # Gutshof
    ("gutshaus", 1392, 66, 0), ("palisade", 1324, 46, 12), ("palisade", 1468, 78, 12), ("mauer_b", 1476, 20, 10),
    ("fass_moos", 1440, 64, 10), ("fass_moos", 1454, 60, 10), ("schrank_a", 1338, 62, 8), ("korb", 1350, 66, 8), ("topf", 1432, 70, 6),
    # Pilzgarten
    ("riesenstumpf", 1450, 356, 16), ("frosch", 1306, 396, 14), ("riesenstumpf", 1380, 316, 16), ("fass_offen", 1484, 400, 10),
    # Schmiede
    ("ofen", 1150, 318, 10), ("fass_offen", 1048, 340, 10), ("regal_b", 1196, 318, 8),
    # Umgestürzte Säulen am Ostende
    ("mauer_b", 1532, 158, 10), ("mauer_a", 1534, 214, 10),
]
CROSSES = [(900, -18), (926, -26), (900, 14), (930, 8), (992, -24), (1020, -12), (990, 10), (1018, 20), (902, 44), (934, 42)]
LANTERNS = [(878, 160), (1012, 162), (1078, 200), (1182, 168), (1272, 200), (1352, 96), (1436, 96), (1168, 300), (936, 108), (1362, 296), (1478, 204)]

# Name, Szene, x, y
MONSTERS = [
    ("Waschbaer1", "waschbaer", 1176, 232), ("Waschbaer2", "waschbaer", 1096, 220), ("Waschbaer3", "waschbaer", 1330, 150),
    ("Waschbaer4", "waschbaer", 1352, 120), ("Waschbaer5", "waschbaer", 1440, 124),
    ("Wache1", "waschbaer", 1116, 366), ("Wache2", "waschbaer", 1172, 364), ("Wache3", "waschbaer", 1146, 384),
    ("Maulwurf1", "maulwurf", 898, 356), ("Maulwurf2", "maulwurf", 990, 364), ("Maulwurf3", "maulwurf", 938, 408), ("Maulwurf4", "maulwurf", 1000, 412),
    ("Eule1", "eule", 912, -4), ("Eule2", "eule", 1006, 0), ("Eule3", "eule", 958, 30),
    ("Giftpilz1", "giftpilz", 1346, 344), ("Giftpilz2", "giftpilz", 1402, 384), ("Giftpilz3", "giftpilz", 1466, 384),
    ("Giftpilz4", "giftpilz", 1424, 330), ("Giftpilz5", "giftpilz", 1288, 268),
    ("Schlange1", "schlange", 1366, 412), ("Schlange2", "schlange", 1490, 346), ("Schlange3", "schlange", 1256, 290), ("Schlange4", "schlange", 1470, 170),
]
# Name, x, y, Inhalt
CHESTS = [
    ("TruheFriedhof", 958, -14, {"item": "weapons/sense", "big": True}),
    ("TruheAcker", 946, 380, {"item": "weapons/heugabel"}),
    ("TruhePilzgarten", 1424, 408, {"coins": 25, "wissen": 12}),
    ("TruheGutshof", 1496, 60, {"coins": 30}),
    ("TruheVersteck", 1556, 384, {"coins": 60}),
]
THORNS = [(784, 150), (788, 172), (782, 194), (806, 160), (810, 184)]
FIRE = (905, 148)
SMITH = (1166, 336)
DOOR = 1385                       # Mitte der Tür am Gutshaus


# --- Szene schreiben ---------------------------------------------------------------------

def scene(cells, rows):
    ext, sub, nodes = [], [], []
    ids = {}

    def use(kind, path):
        if path not in ids:
            ids[path] = "r%d" % (len(ids) + 1)
            ext.append('[ext_resource type="%s" path="res://%s" id="%s"]' % (kind, path, ids[path]))
        return 'ExtResource("%s")' % ids[path]

    def node(name, parent, kind=None, instance=None, groups=None, **props):
        head = '[node name="%s"%s%s%s%s]' % (
            name, ' type="%s"' % kind if kind else "", ' parent="%s"' % parent if parent else "",
            " groups=[%s]" % ", ".join('"%s"' % g for g in groups) if groups else "",
            " instance=%s" % instance if instance else "")
        nodes.append("\n".join([head] + ["%s = %s" % p for p in props.items()]) + "\n")

    vec = lambda x, y: "Vector2(%g, %g)" % (x, y)
    texture = lambda name: use("Texture2D", "assets/props/dorf/%s.png" % name)

    node("Dorf", None, "Node2D", script=use("Script", "scenes/levels/gebiet.gd"), y_sort_enabled="true",
         id='&"dorf"', title='"Verlassenes Dorf"', subtitle='"Hier wohnt schon lange niemand mehr. Oder?"', music='&"dorf"', ambience="4",
         area="Rect2(%d, %d, %d, %d)" % AREA, dusk="Color(0.07, 0.05, 0.2, 0.42)")
    node("Boden", ".", "Sprite2D", z_index="-3", position=vec(LEFT, TOP), centered="false",
         texture=use("Texture2D", "assets/levels/dorf_boden.png"))

    node("Wald", ".", "StaticBody2D", collision_mask="0")
    for i, (x, y, w, h) in enumerate(rectangles(cells)):
        sub.append('[sub_resource type="RectangleShape2D" id="wald%d"]\nsize = %s\n' % (i, vec(w * 16, h * 16)))
        node("Form%d" % i, "Wald", "CollisionShape2D", position=vec(AREA[0] + x * 16 + w * 8, AREA[1] + y * 16 + h * 8),
             shape='SubResource("wald%d")' % i)
    # Der Tümpel: Ebene 5 „Niedrig“, Eulen fliegen darüber hinweg
    sub.append('[sub_resource type="CapsuleShape2D" id="tuempel"]\nradius = 12.0\nheight = 58.0\n')
    node("Tuempel", ".", "StaticBody2D", position=vec(1330, 404), collision_layer="16", collision_mask="0")
    node("Form", "Tuempel", "CollisionShape2D", rotation="1.5707964", shape='SubResource("tuempel")')
    forest_texture = use("Texture2D", "assets/levels/dorf_wald.png")
    for i, (y, _strip) in enumerate(rows):
        node("Baumreihe%d" % i, ".", "Sprite2D", position=vec(LEFT, y), centered="false", offset=vec(0, -33), texture=forest_texture,
             region_enabled="true", region_rect="Rect2(0, %d, %d, 34)" % (i * 34, W))

    deko = use("PackedScene", "scenes/props/deko.tscn")
    for i, (name, x, y, depth) in enumerate(PROPS):
        title = "".join(p.capitalize() for p in name.split("_")) + str(i)
        node(title, ".", instance=deko, position=vec(x, y), texture=texture(name), **({"solid_depth": "%.1f" % depth} if depth else {"solid": "false"}))
    for i, (x, y) in enumerate(CROSSES):
        node("Kreuz%d" % i, ".", instance=deko, position=vec(x, y), texture=texture("kreuz"), solid_depth="4.0")
    for i, (x, y) in enumerate(LANTERNS):
        node("Laterne%d" % i, ".", instance=deko, position=vec(x, y), texture=use("Texture2D", "assets/props/camp/laterne.png"), solid_depth="4.0", light_radius="62.0")

    node("LagerfeuerDorf", ".", instance=use("PackedScene", "scenes/props/campfire.tscn"), position=vec(*FIRE))
    node("Schild", ".", instance=use("PackedScene", "scenes/props/wegweiser.tscn"), position=vec(722, 158),
         text='"Verlassenes Dorf. Betreten auf eigene Gefahr!"')
    node("SchildOsten", ".", instance=use("PackedScene", "scenes/props/wegweiser.tscn"), position=vec(1500, 162),
         text='"Der Weg nach Osten ist verschüttet. Noch."')
    node("Geroell", ".", instance=deko, position=vec(1558, 214), texture=use("Texture2D", "assets/props/geroell.png"), solid_depth="60.0")
    for i, (x, y) in enumerate(THORNS):
        node("Dornen%d" % (i + 1), ".", instance=use("PackedScene", "scenes/props/dornen.tscn"), position=vec(x, y), flag='"dornen:dorf"')
    node("EingangKeller", ".", instance=use("PackedScene", "scenes/props/kellertuer.tscn"), position=vec(DOOR, 66),
         title='"Räuberkeller"', target_level='"res://scenes/levels/raeuberkeller.tscn"')
    for name, kind, x, y in MONSTERS:
        node(name, ".", instance=use("PackedScene", "scenes/monsters/%s.tscn" % kind), position=vec(x, y),
             **({"groups": ["schmied_wache"]} if name.startswith("Wache") else {}))
    for name, x, y, content in CHESTS:
        props = {"position": vec(x, y)}
        if "item" in content:
            props["content"] = use("Resource", "data/%s.tres" % content["item"])
        for key in ("coins", "wissen"):
            if key in content:
                props[key] = str(content[key])
        if content.get("big"):
            props["chest_texture"] = use("Texture2D", "assets/props/chest_big.png")
        node(name, ".", instance=use("PackedScene", "scenes/props/chest.tscn"), **props)
    node("Schmied", ".", instance=use("PackedScene", "scenes/npc/schmied.tscn"), position=vec(*SMITH))

    text = "[gd_scene load_steps=%d format=3]\n\n%s\n\n%s\n%s" % (len(ext) + len(sub) + 1, "\n".join(ext), "\n".join(sub), "\n".join(nodes))
    with open(os.path.join(ROOT, "scenes", "levels", "dorf.tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def check(cells):
    """Ist alles vom Weg aus zu Fuß erreichbar, und steht nichts im Wald?"""
    start = ((700 - AREA[0]) // 16, (176 - AREA[1]) // 16)
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= n[0] < len(cells[0]) and 0 <= n[1] < len(cells) and not cells[n[1]][n[0]] and n not in seen:
                seen.add(n)
                todo.append(n)
    things = [(m[0], m[2], m[3]) for m in MONSTERS] + [(c[0], c[1], c[2]) for c in CHESTS] + [("Feuer",) + FIRE, ("Schmied",) + SMITH, ("Tuer", DOOR, 80)]
    things += [(p[0], p[1], p[2]) for p in PROPS] + [("Laterne", x, y) for x, y in LANTERNS]
    for name, x, y in things:
        cell = (int(x - AREA[0]) // 16, int(y - 4 - AREA[1]) // 16)
        if cell not in seen:
            print("ACHTUNG: %s bei %d,%d steht im Wald" % (name, x, y))


def preview(path, floor, rows):
    img = Image.fromarray(floor)
    things = [(y, Image.fromarray(s), 0, y - 33 - TOP) for y, s in rows]

    def add(tex, x, y):
        things.append((y, tex, int(x - LEFT - tex.width // 2), int(y - TOP - tex.height)))

    for name, x, y, _d in PROPS:
        add(sheet("props", "dorf", name + ".png"), x, y)
    for x, y in CROSSES:
        add(sheet("props", "dorf", "kreuz.png"), x, y)
    for x, y in LANTERNS:
        add(sheet("props", "camp", "laterne.png"), x, y)
    for x, y in THORNS:
        add(sheet("props", "dornen.png"), x, y)
    add(sheet("props", "camp", "feuerstelle.png"), *FIRE)
    add(sheet("props", "geroell.png"), 1558, 214)
    add(sheet("characters", "npc", "schmied.png").crop((0, 0, 16, 16)), *SMITH)
    for name, kind, x, y in MONSTERS:
        add(sheet("monsters", kind, kind + ".png").crop((0, 0, 16, 16)), x, y)
    for name, x, y, c in CHESTS:
        t = sheet("props", "chest_big.png" if c.get("big") else "chest_small.png")
        add(t.crop((0, 0, t.width // 2, t.height)), x, y)
    for y, tex, l, t in sorted(things, key=lambda e: e[0]):
        layer = Image.new("RGBA", img.size)
        layer.paste(tex, (l, t))
        img = Image.alpha_composite(img, layer)
    img.save(path)


def main():
    cells = blocked_cells()
    floor = ground()
    rows = forest(cells)
    os.makedirs(os.path.join(ASSETS, "levels"), exist_ok=True)
    Image.fromarray(floor).save(os.path.join(ASSETS, "levels", "dorf_boden.png"))
    Image.fromarray(np.concatenate([s for _y, s in rows])).save(os.path.join(ASSETS, "levels", "dorf_wald.png"))
    check(cells)
    scene(cells, rows)
    if len(sys.argv) > 1:
        preview(sys.argv[1], floor, rows)
    print("Dorf: %d Baumreihen, %d Waldstücke, %d Monster, %d Kisten" % (len(rows), len(rectangles(cells)), len(MONSTERS), len(CHESTS)))


if __name__ == "__main__":
    main()
