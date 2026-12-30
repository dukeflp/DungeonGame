"""Schneidet und färbt die Grafiken für Lager, Schilde und Zauber (Phase 4).

Aufruf (Pillow muss installiert sein), mit dem Pfad zum entpackten Paket:
    python tools/make_phase4_assets.py "<Pfad>/Ninja Adventure - Asset Pack"
"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
PACK = sys.argv[1]
CLEAR = (0, 0, 0, 0)
OUTLINE = (16, 12, 22, 255)

# Ausschnitte aus tileset_camp.png (links, oben, rechts, unten)
CAMP = {
    "zelt_hell": (64, 0, 112, 48),
    "zelt_dunkel": (112, 0, 160, 48),
    "feuerstelle": (192, 80, 224, 111),
    "fass": (64, 96, 96, 128),
    "kiste": (64, 80, 80, 96),
    "sack": (80, 80, 96, 96),
    "laterne": (96, 80, 112, 112),
    "banner": (112, 80, 128, 112),
    "teppich": (128, 80, 160, 112),
    "tisch": (16, 80, 48, 112),
    "bank": (0, 112, 48, 128),
    "hocker": (48, 80, 64, 96),
    "buch": (112, 128, 128, 144),
}

# Farbverläufe dunkel -> hell für die drei Schilde
SHIELDS = {
    "schild_holz": [(92, 52, 30), (150, 92, 48), (196, 132, 74), (232, 184, 120)],
    "schild_eisen": [(74, 92, 112), (126, 150, 172), (176, 200, 214), (240, 248, 252)],
    "schild_gold": [(150, 84, 30), (222, 148, 48), (250, 204, 84), (255, 246, 190)],
}

SPELLS = {"feuerball": "Fireball", "frostwelle": "BookIce", "heilung": "Heal"}


def save(img, *path):
    full = os.path.join(ASSETS, *path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full)
    print("geschrieben:", os.path.relpath(full, ROOT), img.size)


def load(*path):
    return Image.open(os.path.join(PACK, *path)).convert("RGBA")


def lum(p):
    return 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]


def recolor(img, ramp):
    colors = sorted({p[:3] for p in img.get_flattened_data() if p[3] > 0 and lum(p) > 45}, key=lum)
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            if p[3] == 0 or lum(p) <= 45:
                continue
            i = colors.index(p[:3]) / max(len(colors) - 1, 1)
            out.putpixel((x, y), ramp[round(i * (len(ramp) - 1))] + (255,))
    return out


def round_icon(img):
    """Quadratisches Zauber-Symbol rund ausschneiden, mit dunklem Rand."""
    n = img.width
    out = Image.new("RGBA", (n, n), CLEAR)
    c = (n - 1) / 2
    for y in range(n):
        for x in range(n):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if d <= n / 2 - 1:
                out.putpixel((x, y), img.getpixel((x, y)))
            elif d <= n / 2:
                out.putpixel((x, y), OUTLINE)
    return out


def hud_shield():
    """Schild-Anzeige neben den Herzen: leer, 1/4, 1/2, 3/4, voll (je 16x16)."""
    rows = [15, 15, 15, 15, 15, 15, 15, 13, 13, 11, 9, 7, 3]
    mask = set()
    for i, w in enumerate(rows):
        for x in range(w):
            mask.add((8 - w // 2 + x, 2 + i))

    def ring(cells):
        return {c for c in cells if any((c[0] + dx, c[1] + dy) not in cells for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}

    border = ring(mask)
    inner = mask - border
    white = ring(inner)
    core = inner - white
    img = Image.new("RGBA", (80, 16), CLEAR)
    for f in range(5):
        for x, y in mask:
            quarter = (0 if x < 8 else 3) if y < 8 else (1 if x < 8 else 2)  # wie beim Herz
            on = quarter < f
            if (x, y) in border:
                c = OUTLINE
            elif (x, y) in white:
                c = (238, 244, 250, 255)
            elif on:
                c = (150, 214, 255, 255) if (x + y) % 7 == 3 and y < 9 else (84, 156, 232, 255) if x < 9 else (62, 122, 204, 255)
            else:
                c = (50, 48, 62, 255)
            img.putpixel((f * 16 + x, y), c)
    return img


def main():
    camp = load("Backgrounds", "Tilesets", "tileset_camp.png")
    for name, box in CAMP.items():
        part = camp.crop(box)
        part = part.crop(part.getbbox())
        save(part, "props", "camp", name + ".png")
    shield = load("Items", "Equipment", "Weapon", "Shield.png")
    shield = shield.crop(shield.getbbox())
    for name, ramp in SHIELDS.items():
        save(recolor(shield, ramp), "items", name + ".png")
    for name, source in SPELLS.items():
        save(round_icon(load("Ui", "Skill Icon", "Spell", source + ".png")), "icons", "zauber_%s.png" % name)
    circle = load("Items", "Magic", "AlchemyCircle.png")
    save(circle.crop(circle.getbbox()), "props", "camp", "magiekreis.png")
    save(hud_shield(), "ui", "shield.png")
    save(recolor(load("Items", "Treasure", "Coin2.png"), SHIELDS["schild_gold"][1:]), "items", "muenze.png")


if __name__ == "__main__":
    main()
