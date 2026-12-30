"""Erzeugt die Grafiken für die Höhlen (Phase 5): Höhlenkacheln, Eingänge,
Monster, Endgegner, Türen und Beute.

Aufruf (Pillow muss installiert sein), mit dem Pfad zum entpackten Paket:
    python tools/make_phase5_assets.py "<Pfad>/Ninja Adventure - Asset Pack"
"""
import math
import os
import random
import shutil
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
PACK = sys.argv[1]
CLEAR = (0, 0, 0, 0)
T = 16

# Farben je Höhle: Felsoberseite, Kante (hell nach dunkel), Felswand, Boden, Abgrund
THEMES = {
    "hoehle": {
        "top": [(20, 20, 34), (25, 25, 41)],
        "rim": [(134, 146, 176), (88, 98, 132), (54, 58, 86), (36, 37, 58)],
        "face": [(98, 108, 140), (74, 80, 112), (58, 62, 92), (42, 44, 70)],
        "floor": [(116, 108, 116), (107, 99, 109), (126, 118, 124), (92, 84, 96)],
        "pit": [(38, 84, 138), (48, 104, 160), (120, 190, 226), (30, 62, 108)],
    },
    "glut": {
        "top": [(32, 16, 22), (39, 20, 26)],
        "rim": [(214, 126, 84), (154, 74, 58), (98, 44, 44), (60, 28, 34)],
        "face": [(168, 84, 62), (128, 58, 50), (98, 42, 42), (70, 30, 36)],
        "floor": [(118, 88, 84), (108, 79, 77), (130, 99, 92), (90, 62, 64)],
        "pit": [(224, 92, 32), (246, 138, 46), (255, 214, 110), (160, 48, 26)],
    },
}


def save(img, *path):
    full = os.path.join(ASSETS, *path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full)
    print("geschrieben:", os.path.relpath(full, ROOT), img.size)


def load(*path):
    return Image.open(os.path.join(PACK, *path)).convert("RGBA")


def copy(src, *dst):
    full = os.path.join(ASSETS, *dst)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    shutil.copyfile(os.path.join(PACK, *src), full)


# Bit -> Nachbar. Dieselbe Reihenfolge wie in dungeon.gd.
NEIGHBOURS = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]


def edge_distance(x, y, mask):
    """Abstand eines Pixels zum nächsten offenen Nachbarfeld (99 = keins)."""
    best = 99.0
    for bit, (dx, dy) in enumerate(NEIGHBOURS):
        if not mask & (1 << bit):
            continue
        ex = 0 if dx == 0 else (T - 1 - x if dx > 0 else x)
        ey = 0 if dy == 0 else (T - 1 - y if dy > 0 else y)
        best = min(best, math.hypot(ex, ey) if dx and dy else max(ex, ey))
    return best


def wobble(x, y, seed):
    return random.Random(x * 7919 + y * 104729 + seed * 31).random()


def cave_tiles(theme):
    c = THEMES[theme]
    img = Image.new("RGBA", (16 * T, 34 * T), CLEAR)

    def put(tx, ty, x, y, rgb):
        img.putpixel((tx * T + x, ty * T + y), rgb + (255,))

    # Reihe 0-15: Fels von oben, Nummer = offene Nachbarn
    for mask in range(256):
        tx, ty = mask % 16, mask // 16
        for y in range(T):
            for x in range(T):
                d = edge_distance(x, y, mask)
                n = wobble(x // 2, y // 2, 3)
                if d < 1:
                    rgb = c["rim"][0] if n > 0.25 else c["rim"][1]
                elif d < 3:
                    rgb = c["rim"][1] if n > 0.4 else c["rim"][2]
                elif d < 5 + n * 2:
                    rgb = c["rim"][2] if n > 0.55 else c["rim"][3]
                elif d < 8:
                    rgb = c["rim"][3] if n > 0.6 else c["top"][1]
                else:
                    rgb = c["top"][1] if wobble(x // 3, y // 2, 8) > 0.8 else c["top"][0]
                put(tx, ty, x, y, rgb)

    # Reihe 16: Boden in 8 Varianten (meist schlicht)
    for v in range(8):
        rnd = random.Random(v + 40)
        for y in range(T):
            for x in range(T):
                n = wobble(x // 3 + v * 9, y // 2, 11)
                put(v, 16, x, y, c["floor"][1] if n > 0.78 else c["floor"][0])
        if v in (2, 5):  # Risse
            x, y = rnd.randint(3, 7), rnd.randint(2, 5)
            for _ in range(8):
                put(v, 16, x, y, c["floor"][3])
                x, y = min(x + rnd.choice([0, 1, 1]), 14), min(y + rnd.choice([0, 1]), 14)
        if v in (3, 6, 7):  # Kiesel
            for _ in range(2 if v != 7 else 4):
                x, y = rnd.randint(2, 11), rnd.randint(2, 11)
                for dx, dy, k in [(0, 0, 2), (1, 0, 2), (0, 1, 2), (1, 1, 3), (2, 1, 3), (0, 2, 3), (1, 2, 3)]:
                    put(v, 16, x + dx, y + dy, c["floor"][k])

    # Reihe 17: Felswand von vorn, 4 Varianten x (links offen, rechts offen)
    for v in range(4):
        for side in range(4):
            tx = v * 4 + side
            for y in range(T):
                for x in range(T):
                    block = (x + (4 if (y // 5) % 2 else 0) + v * 3) % 9
                    n = wobble(x // 2 + v * 11, y // 2, 21)
                    k = 1 if n > 0.35 else 2
                    if y % 5 == 4 or block == 0:
                        k = 2 if n > 0.4 else 3
                    if y < 2:
                        k = 0
                    if y > 12:
                        k = 3 if y > 13 else 2
                    if (side & 1 and x == 0) or (side & 2 and x == T - 1):
                        k = 3
                    put(tx, 17, x, y, c["face"][k])

    # Reihe 18-33: Abgrund (Wasser oder Lava), Nummer = Nachbarn, die kein Abgrund sind
    for mask in range(256):
        tx, ty = mask % 16, 18 + mask // 16
        for y in range(T):
            for x in range(T):
                d = edge_distance(x, y, mask)
                wave = math.sin(x * 0.8 + math.sin(y * 0.7) * 1.6) + math.sin(y * 1.2 + x * 0.25)
                rgb = c["pit"][2] if wave > 1.72 else c["pit"][1] if wave > 0.7 else c["pit"][0]
                if mask & 1 and y < 5:  # Oben sieht man die Kante in die Tiefe
                    rgb = c["face"][1] if y < 2 else c["face"][2] if y < 4 else c["face"][3]
                elif d < 1:
                    rgb = c["floor"][3]
                elif d < 2:
                    rgb = c["pit"][3]
                put(tx, ty, x, y, rgb)
    return img


def entrance(theme, glow):
    """Felshügel mit Höhleneingang, 64x52, Eingang unten in der Mitte."""
    c = THEMES[theme]
    w, h = 64, 52
    img = Image.new("RGBA", (w, h), CLEAR)
    cx = w / 2 - 0.5
    outline = (16, 12, 22)

    def inside(x, y):
        if y >= h - 1 or x < 1 or x > w - 2:
            return False
        t = (h - y) / h
        half = 30 * math.sqrt(max(0.0, 1 - t ** 2.6)) + 1.4 * math.sin(y * 0.9) + 1.2 * math.sin(x * 0.7)
        return abs(x - cx) < half and y > 2

    def door(x, y):
        dy = h - 1 - y
        return abs(x - cx) < 9.5 and (dy < 16 or (x - cx) ** 2 + (dy - 16) ** 2 < 92)

    for y in range(h):
        for x in range(w):
            if not inside(x, y):
                continue
            edge = any(not inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, -1)))
            if door(x, y):
                dy = h - 1 - y
                k = max(0.0, 1 - dy / 22)
                rgb = tuple(int(10 + g * k * 0.5) for g in glow)
                img.putpixel((x, y), rgb + (255,))
                continue
            rim = any(door(x + dx, y + dy) for dx in (-2, -1, 0, 1, 2) for dy in (0, 1, 2))
            n = wobble(x // 3, y // 3, 5)
            light = 1 - (x / w * 0.5 + y / h * 0.6)
            k = 0 if light + n * 0.35 > 0.86 else 1 if light + n * 0.4 > 0.5 else 2 if light + n * 0.3 > 0.2 else 3
            rgb = outline if edge else c["rim"][0] if rim and (x + y) % 5 else c["face"][k]
            img.putpixel((x, y), rgb + (255,))
    return img


def recolor(img, ramp, min_lum=45):
    def lum(p):
        return 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]
    colors = sorted({p[:3] for p in img.get_flattened_data() if p[3] > 0 and lum(p) > min_lum}, key=lum)
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            if p[3] and lum(p) > min_lum:
                i = colors.index(p[:3]) / max(len(colors) - 1, 1)
                out.putpixel((x, y), ramp[round(i * (len(ramp) - 1))] + (255,))
    return out


def frames_tres(path, texture, names):
    """SpriteFrames-Datei. names: Name -> (Liste von Rechtecken, Tempo)"""
    subs, anims, count = [], [], 0
    for name, (rects, speed) in names.items():
        parts = []
        for r in rects:
            subs.append('[sub_resource type="AtlasTexture" id="f%d"]\natlas = ExtResource("1_tex")\nregion = Rect2(%d, %d, %d, %d)\n' % ((count,) + r))
            parts.append('{\n"duration": 1.0,\n"texture": SubResource("f%d")\n}' % count)
            count += 1
        anims.append('{\n"frames": [%s],\n"loop": true,\n"name": &"%s",\n"speed": %.1f\n}' % (", ".join(parts), name, speed))
    text = '[gd_resource type="SpriteFrames" load_steps=%d format=3]\n\n[ext_resource type="Texture2D" path="%s" id="1_tex"]\n\n%s\n[resource]\nanimations = [%s]\n' % (
        count + 2, texture, "\n".join(subs), ", ".join(anims))
    with open(os.path.join(ASSETS, path), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def monster(folder, *source):
    copy(source, "monsters", folder, folder + ".png")
    names = {}
    for col, d in enumerate(["down", "up", "left", "right"]):
        names["idle_" + d] = ([(col * 16, row * 16, 16, 16) for row in range(4)], 6.0)
    frames_tres("monsters/%s/%s_frames.tres" % (folder, folder), "res://assets/monsters/%s/%s.png" % (folder, folder), names)


def boss(folder, source, size, count):
    copy(("Actor", "Boss", source, "Idle.png"), "monsters", folder, folder + ".png")
    rects = [(i * size, 0, size, size) for i in range(count)]
    frames_tres("monsters/%s/%s_frames.tres" % (folder, folder), "res://assets/monsters/%s/%s.png" % (folder, folder),
                {"idle_" + d: (rects, 7.0) for d in ["down", "up", "left", "right"]})


def main():
    for theme in THEMES:
        save(cave_tiles(theme), "tilesets", theme + ".png")
    save(entrance("hoehle", (90, 130, 210)), "props", "eingang_hoehle.png")
    save(entrance("glut", (255, 130, 50)), "props", "eingang_glut.png")

    dungeon = load("Backgrounds", "Tilesets", "TilesetDungeon.png")
    cell = lambda x, y: dungeon.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16))
    save(cell(0, 0), "props", "schloss.png")
    save(cell(4, 1), "props", "stacheln_zu.png")
    save(cell(5, 1), "props", "stacheln_offen.png")
    save(recolor(cell(7, 3), [(40, 86, 150), (84, 170, 230), (176, 236, 255), (255, 255, 255)]), "props", "kristall_blau.png")
    save(recolor(cell(7, 3), [(150, 50, 30), (232, 110, 40), (255, 190, 90), (255, 250, 210)]), "props", "kristall_rot.png")
    element = load("Backgrounds", "Tilesets", "TilesetElement.png")
    pot = element.crop((16, 0, 32, 16))
    save(pot.crop(pot.getbbox()), "props", "krug.png")

    copy(("Items", "Treasure", "GoldKey.png"), "items", "schluessel.png")
    heart = Image.open(os.path.join(ASSETS, "ui", "heart.png")).convert("RGBA").crop((64, 0, 80, 16))
    save(heart, "items", "herzkristall.png")
    save(heart.crop(heart.getbbox()).resize((9, 8), Image.NEAREST), "items", "herz_klein.png")
    copy(("FX", "Particle", "Rock.png"), "fx", "truemmer.png")
    copy(("FX", "Particle", "Vase.png"), "fx", "scherben.png")
    copy(("FX", "Projectile", "EnergyBall.png"), "fx", "energieball.png")

    copy(("Items", "WeaponCharacter", "Sword2", "Sprite.png"), "weapons", "rubin.png")
    copy(("Items", "WeaponCharacter", "Hammer", "Sprite.png"), "weapons", "hammer.png")
    copy(("Items", "WeaponCharacter", "Sai", "Sprite.png"), "weapons", "sai.png")
    copy(("Items", "WeaponCharacter", "Lance", "Sprite.png"), "weapons", "lanze.png")
    save(recolor(load("Items", "WeaponCharacter", "BigSword", "Sprite.png"),
                 [(120, 30, 24), (214, 70, 30), (255, 150, 50), (255, 226, 130)]), "weapons", "glutklinge.png")
    save(recolor(load("Items", "WeaponCharacter", "BigSword", "Sprite.png"),
                 [(34, 60, 120), (70, 140, 220), (150, 224, 255), (240, 255, 255)]), "weapons", "geisterklinge.png")

    m = ("Actor", "Monster")
    monster("totenkopf", *m, "SkullBlue", "SpriteSheet.png")
    monster("spinne", *m, "SpiderRed", "SpriteSheet.png")
    monster("irrlicht", *m, "Spirit", "SpriteSheet.png")
    monster("zyklop", *m, "Cyclope", "SpriteSheet.png")
    monster("flaemmchen", *m, "Flam", "SpriteSheet.png")
    monster("glutspinne", *m, "SpiderYellow", "SpriteSheet.png")
    boss("geisterkoenig", "GiantSpirit", 50, 5)
    boss("flammenfuerst", "GiantFlam", 50, 5)

    for src, dst in [(("Elemental", "Explosion2.wav"), "boss_tod.wav"), (("Hit & Impact", "Impact3.wav"), "aufprall.wav"),
                     (("Magic & Skill", "Magic2.wav"), "schuss.wav"), (("Hit & Impact", "Hit5.wav"), "zerbrechen.wav"),
                     (("Magic & Skill", "Spirit.wav"), "boss_bruellen.wav"), (("Bonus", "Bonus2.wav"), "schluessel.wav")]:
        copy(("Audio", "Sounds") + src, "sounds", dst)
    copy(("Audio", "Jingles", "Secret4.wav"), "sounds", "geheimnis.wav")
    copy(("Audio", "Jingles", "Success4.wav"), "sounds", "sieg.wav")


if __name__ == "__main__":
    main()
