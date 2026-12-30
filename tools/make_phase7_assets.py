"""Erzeugt die Grafiken und Töne für das verlassene Dorf und die Weltkarte (Phase 7).

Aufruf (Pillow muss installiert sein), mit dem Pfad zum entpackten Paket:
    python tools/make_phase7_assets.py "<Pfad>/Ninja Adventure - Asset Pack"

Die Karte des Dorfs selbst baut tools/make_dorf.py.
"""
import math
import os
import random

from PIL import Image, ImageDraw

import make_phase5_assets as p5
from make_phase5_assets import ASSETS, copy, frames_tres, load, monster, recolor, save

INK = (20, 27, 27, 255)
COLORS = {
    "k": INK, "w": (236, 240, 244, 255), "s": (164, 178, 190, 255), "d": (104, 116, 134, 255),
    "b": (150, 92, 62, 255), "B": (106, 60, 50, 255), "y": (255, 207, 74, 255), "o": (224, 140, 50, 255),
    "r": (200, 62, 56, 255), "R": (140, 44, 58, 255), "p": (236, 214, 168, 255), "P": (200, 168, 118, 255),
    "g": (110, 160, 60, 255), "u": (98, 176, 214, 255), "c": (186, 130, 86, 255),
}


def pixels(*rows):
    """Kleines Bild aus Buchstaben, ein Zeichen pro Pixel."""
    img = Image.new("RGBA", (max(map(len, rows)), len(rows)), p5.CLEAR)
    for y, row in enumerate(rows):
        for x, letter in enumerate(row):
            if letter != ".":
                img.putpixel((x, y), COLORS[letter])
    return img


def trim(img):
    return img.crop(img.getbbox())


# --- Häuser und Deko aus dem Kachelset „Verlassenes Dorf“ ------------------------

DORF = {  # Name: Ausschnitt in Kacheln (links, oben, rechts, unten)
    "haus_lehm": (0, 0, 4, 3), "ruine_kreuz": (4, 0, 8, 3), "ruine_klein": (8, 0, 11, 3),
    "haus_gruen": (11, 0, 14, 3), "haus_hell": (11, 3, 14, 6), "stelzenhaus": (14, 0, 17, 5),
    "unterstand": (17, 0, 20, 3), "gutshaus": (12, 6, 16, 11), "huette": (16, 5, 20, 10),
    "statue": (0, 3, 2, 5), "saeule": (2, 3, 3, 6), "stein_hoch": (3, 3, 4, 5), "fass_moos": (4, 3, 5, 5),
    "fass_offen": (5, 3, 6, 5), "frosch": (9, 5, 11, 7), "mauer_a": (17, 3, 20, 4), "mauer_b": (17, 4, 20, 5),
    "mauer_c": (14, 5, 16, 6), "karren": (9, 7, 11, 9), "palisade": (9, 9, 12, 11), "riesenstumpf": (7, 8, 9, 12),
    "pfosten_a": (0, 5, 1, 6), "pfosten_b": (1, 5, 2, 6), "brett_a": (9, 11, 10, 12), "brett_b": (10, 11, 11, 12),
    "ofen": (11, 11, 12, 12), "korb": (12, 11, 13, 12), "topf": (14, 11, 15, 12),
    "schrank_a": (16, 10, 17, 12), "schrank_b": (17, 10, 18, 12), "regal_a": (18, 10, 19, 12), "regal_b": (19, 10, 20, 12),
}


def village():
    sheet = Image.open(os.path.join(ASSETS, "tilesets", "village_abandoned.png")).convert("RGBA")
    for name, (l, t, r, b) in DORF.items():
        save(trim(sheet.crop((l * 16, t * 16, r * 16, b * 16))), "props", "dorf", name + ".png")
    # Grabkreuz: nur das Holzkreuz aus der kleinen Ruine, ohne die Bretter dahinter
    save(pixels("...kkk...", "...kbk...", "...kbk...", "kkkkbkkkk", "kbbbbbbbk", "kBBBbBBBk", "kkkkbkkkk", "...kbk...", "...kbk...",
                "...kbk...", "...kBk...", "..kkBkk..", ".kgkBkgk.", "kggggggBk", ".kkkkkkk."), "props", "dorf", "kreuz.png")


# --- Dornen --------------------------------------------------------------------

def thorns():
    """Dornenbusch, 38x34: dicke, verschlungene Ranken mit langen hellen Stacheln."""
    rnd = random.Random(12)
    w, h = 38, 34
    img = Image.new("RGBA", (w, h), p5.CLEAR)
    body = [(19, 21, 12), (9, 24, 8), (29, 24, 8), (13, 14, 7), (25, 14, 7)]
    for y in range(h):
        for x in range(w):
            if y < h - 1 and any((x - cx) ** 2 + (y - cy) ** 2 < r * r for cx, cy, r in body):
                img.putpixel((x, y), (38, 48, 50, 255) if (x * 3 + y * 5) % 7 else (50, 66, 56, 255))
    vines = []
    for x, y, a, turn in ((4, 29, -0.9, 0.085), (34, 29, -2.25, -0.085), (10, 31, -1.3, 0.14), (28, 31, -1.8, -0.14),
                          (18, 31, -1.9, 0.11), (21, 31, -1.1, -0.12), (3, 21, -0.2, -0.07), (35, 20, -2.95, 0.08)):
        points = []
        for _ in range(30):
            points.append((x, y, a))
            x, y, a = x + math.cos(a), y + math.sin(a), a + turn
        vines.append(points)

    def dot(x, y, color, size):
        for dy in range(-size, size + 1):
            for dx in range(-size, size + 1):
                if abs(dx) + abs(dy) <= size and 0 <= round(x) + dx < w and 0 <= round(y) + dy < h - 1:
                    img.putpixel((round(x) + dx, round(y) + dy), color)

    for points in vines:
        light, dark = rnd.choice([((150, 96, 104, 255), (98, 60, 82, 255)), ((134, 128, 76, 255), (84, 88, 62, 255))])
        for x, y, _a in points:
            dot(x, y, INK, 2)
        for i, (x, y, a) in enumerate(points):  # Stacheln, abwechselnd links und rechts
            if i % 6 == 3:
                side = 1 if i % 12 == 3 else -1
                for k in range(2, 5):
                    sx, sy = round(x + math.cos(a + 1.57 * side) * k), round(y + math.sin(a + 1.57 * side) * k)
                    if 0 <= sx < w and 0 <= sy < h - 1:
                        img.putpixel((sx, sy), (244, 226, 190, 255) if k > 2 else (196, 160, 130, 255))
        for x, y, _a in points:
            dot(x, y, dark, 1)
        for x, y, _a in points:
            dot(x, y - 0.6, light, 0)
    return img


def rockfall():
    """Geröllhaufen, 44x76, der den Weg nach Osten versperrt."""
    rnd = random.Random(8)
    w, h = 44, 76
    img = Image.new("RGBA", (w, h), p5.CLEAR)
    tones = [(196, 184, 160, 255), (160, 146, 128, 255), (122, 108, 100, 255), (88, 78, 80, 255)]
    rocks = [(12, 16, 10, 8), (30, 14, 12, 9), (21, 27, 12, 9), (8, 34, 8, 7), (35, 33, 9, 8), (14, 46, 12, 9), (31, 47, 12, 10),
             (22, 59, 11, 9), (7, 60, 7, 6), (37, 62, 7, 7), (14, 69, 8, 6), (30, 69, 7, 6)]
    for cx, cy, rx, ry in rocks:
        bumps = [rnd.uniform(0.86, 1.08) for _ in range(9)]
        for y in range(h):
            for x in range(w):
                dx, dy = (x - cx) / rx, (y - cy) / ry
                r = math.hypot(dx, dy)
                k = (math.atan2(dy, dx) / math.tau % 1) * 9
                limit = bumps[int(k) % 9] * (1 - k % 1) + bumps[(int(k) + 1) % 9] * (k % 1)
                if r < limit:
                    light = -dx * 0.5 - dy * 0.8
                    tone = 0 if light > 0.5 else 1 if light > 0.05 else 2 if light > -0.45 else 3
                    img.putpixel((x, y), INK if r > limit - 1.25 / min(rx, ry) else tones[tone])
        for _ in range(3):  # Moos
            mx, my = cx + rnd.randint(-rx // 2, rx // 2), cy - rnd.randint(1, max(ry - 4, 2))
            for k in range(rnd.randint(2, 4)):
                if 0 <= mx + k < w and img.getpixel((mx + k, my)) not in (INK, p5.CLEAR):
                    img.putpixel((mx + k, my), (134, 154, 72, 255))
    return img


# --- Monster ---------------------------------------------------------------------

def monsters():
    m = ("Actor", "Monster")
    monster("waschbaer", *m, "Racoon", "SpriteSheet.png")
    monster("goldwaschbaer", *m, "GoldRacoon", "SpriteSheet.png")
    monster("maulwurf", *m, "Mole", "Mole.png")
    copy((*m, "Mushroom", "mushroom.png"), "monsters", "giftpilz", "giftpilz.png")
    names = {"idle_" + d: ([(i * 16, row * 16, 16, 16) for row in (0, 1, 2, 1)], 4.0) for i, d in enumerate(["down", "up", "left", "right"])}
    names["versteckt"] = ([(0, 48, 16, 16)], 1.0)
    frames_tres("monsters/giftpilz/giftpilz_frames.tres", "res://assets/monsters/giftpilz/giftpilz.png", names)
    monster("schlange", *m, "Snake3", "Snake3.png")
    monster("eule", *m, "Owl", "Owl.png")

    # Räuberkönig: alle Bewegungen in ein Bild, eine Zeile pro Bewegung
    size = 60
    rows = [("Idle", 6), ("Charge", 2), ("Attack", 4), ("Jump", 5)]
    sheet = Image.new("RGBA", (size * 6, size * len(rows)), p5.CLEAR)
    for row, (name, count) in enumerate(rows):
        sheet.alpha_composite(load("Actor", "Boss", "GiantRacoon", name + ".png"), (0, row * size))
    save(sheet, "monsters", "raeuberkoenig", "raeuberkoenig.png")
    cells = lambda row, count: [(i * size, row * size, size, size) for i in range(count)]
    names = {"idle_" + d: (cells(0, 6), 7.0) for d in ["down", "up", "left", "right"]}
    names["charge"] = (cells(1, 2), 8.0)
    names["attack"] = (cells(2, 4), 12.0)
    names["jump"] = (cells(3, 5), 8.0)
    frames_tres("monsters/raeuberkoenig/raeuberkoenig_frames.tres", "res://assets/monsters/raeuberkoenig/raeuberkoenig.png", names)

    # Der Erdhügel, unter dem der Maulwurf wühlt
    save(pixels(".....kkkkk......", "...kkcbcbbkk....", "..kcbbbbcbbbk...", ".kcbbcbbbbbbBk..", "kbbbbbbbBbbbBBk.", "kBBbBBbBBBBBBBk.", ".kkkkkkkkkkkkk.."),
         "monsters", "maulwurf", "erdhuegel.png")


# --- Waffen, Gegenstände ------------------------------------------------------------

def items():
    save(pixels("...kkkkkkkk..", "..kwwwwwwwskk", ".kwwsssssssdk", "kwwsskkkkbBdk", "kwsk....kbBk.", "kwk.....kbBk.", "kk......kbBk.",
                "........kbBk.", ".......kbBk..", ".......kbBk..", ".......kbBk..", ".......kbBk..", "......kbBk...", "......kbBk...",
                "......kyyk...", "......kbBk...", "......kBBk...", "......kkkk..."), "weapons", "sense.png")
    save(pixels(".k...k...k.", "kwk.kwk.kwk", "kwk.kwk.kwk", "kyk.kyk.kyk", "kyk.kyk.kyk", "koykkoykkoyk"[:11], ".koyooyooyk",
                "..krrrrrrk.", "..krRRRRrk.", "..krRRRRrk.", "...krRRrk..", "...krRRrk..", "....kkkk..."), "weapons", "koenigsklaue.png")
    copy(("Items", "WeaponCharacter", "Fork", "Sprite.png"), "weapons", "heugabel.png")
    shield = Image.open(os.path.join(ASSETS, "items", "schild_gold.png")).convert("RGBA")
    save(recolor(shield, [(58, 42, 110), (104, 76, 190), (150, 130, 240), (214, 232, 255)]), "items", "schild_runen.png")
    save(pixels("...kkk.......", "kkkpppkkkkkk.", "kpppppPPpppPk", "kpgppPPPpprPk", "kpggpPPPprrrk", "kppggPPPpprPk", "kpppggPPpbpPk", "kpuupgPPbbpPk",
                "kpuuppbbPppPk", "kppuppPPPppPk", "kkkpppPPkkkkk", "...kkkkk....."), "ui", "karte.png")

    red = pixels("..kkkkkkkkkk..", ".kyyoooooooRk.", "kyrrrrrrrrrRRk", "kkkkkkkkkkkkkk", "krrroorrrrrRRk", "krrroorrrrrRRk", "kdsssssssssddk", "krrrryyrrrrRRk",
                 "krrryyyyrrrRRk", "krryywwyyrrRRk", "krryywwyyrrRRk", "krrryyyyrrrRRk", "kdsssssssssddk", "krrrrrrrrrRRRk", "krrrrrrrrrRRRk", "kkrrrrrrrRRRkk", ".kkkkkkkkkkkk.")
    save(red, "props", "pulverfass.png")

    save(thorns(), "props", "dornen.png")
    save(rockfall(), "props", "geroell.png")
    save(pixels(".....kkkk......", "kkkkkbbbbkkkkk.", "kbcccccccccccBk", "kckkckkkckkckBk", "kccccccccccccBk", "kckkkckkckkkcBk", "kBBBBBBBBBBBBBk", ".kkkkkBbkkkkkk.",
                ".....kBbk......", ".....kBbk......", ".....kBbk......", "....kgBbgk.....", "....kkkkkk....."), "props", "wegweiser.png")
    cage = Image.new("RGBA", (26, 30), p5.CLEAR)
    d = ImageDraw.Draw(cage)
    for x in range(1, 25, 5):
        d.rectangle([x - 1, 3, x + 1, 28], fill=INK)
        d.line([(x, 3), (x, 28)], fill=COLORS["s"])
    for y in (1, 26):
        d.rectangle([0, y - 1, 25, y + 2], fill=INK)
        d.line([(1, y), (24, y)], fill=COLORS["w"] if y == 1 else COLORS["s"])
        d.line([(1, y + 1), (24, y + 1)], fill=COLORS["d"])
    save(cage, "props", "kaefig.png")
    copy(("FX", "Environment", "Fog.png"), "fx", "nebel.png")
    save(load("FX", "Attack", "ClawDouble", "SpriteSheet.png"), "fx", "krallen.png")
    save(load("FX", "Slash", "SpriteSheetCircular.png"), "fx", "rundum.png")
    sheet = load("Actor", "Character", "Hunter", "SpriteSheet.png")
    save(sheet, "characters", "npc", "schmied.png")
    save(load("Actor", "Character", "Hunter", "Faceset.png"), "characters", "npc", "schmied_gesicht.png")


# --- Keller ---------------------------------------------------------------------

def cellar():
    p5.THEMES["keller"] = {
        "top": [(24, 23, 28), (30, 28, 33)],
        "rim": [(158, 148, 116), (112, 106, 88), (74, 70, 66), (44, 42, 46)],
        "face": [(142, 118, 92), (110, 90, 76), (84, 68, 62), (56, 46, 48)],
        "floor": [(112, 100, 86), (103, 92, 80), (126, 113, 96), (82, 72, 66)],
        "pit": [(62, 104, 62), (78, 128, 66), (156, 200, 104), (44, 74, 52)],
    }
    save(p5.cave_tiles("keller"), "tilesets", "keller.png")


# --- Töne und Musik ----------------------------------------------------------------

def wind():
    """Leiser Wind als kleine OGG-Datei (braucht das Paket soundfile)."""
    import soundfile
    data, rate = soundfile.read(os.path.join(p5.PACK, "Audio", "Sounds", "Ambient", "Wind2.wav"), dtype="float32")
    if data.ndim > 1:
        data = data.mean(axis=1)
    data = data[:rate * 18]
    fade = rate * 2  # Anfang und Ende überblenden, damit die Schleife nicht knackt
    ramp = [i / fade for i in range(fade)]
    data[:fade] = data[:fade] * ramp + data[-fade:] * ramp[::-1]
    path = os.path.join(ASSETS, "sounds", "wind.ogg")
    data = data[:-fade]
    with soundfile.SoundFile(path, "w", rate, 1, format="OGG", subtype="VORBIS") as out:
        for i in range(0, len(data), 4096):  # am Stück geschrieben stürzt die Bibliothek ab
            out.write(data[i:i + 4096])
    print("geschrieben:", os.path.relpath(path, os.path.dirname(ASSETS)))


def sounds():
    for src, dst in [(("Bonus", "Gold2.wav"), "diebstahl.wav"), (("Elemental", "Explosion5.wav"), "graben.wav"),
                     (("Magic & Skill", "Strange.wav"), "sporen.wav"), (("Whoosh & Slash", "Slash4.wav"), "kralle.wav"),
                     (("Hit & Impact", "Hit7.wav"), "amboss.wav"), (("Menu", "Menu11.wav"), "karte.wav"),
                     (("Elemental", "Fire2.wav"), "brennen.wav"),
                     (("Voice", "Voice5.wav"), "voice_schmied.wav")]:
        copy(("Audio", "Sounds") + src, "sounds", dst)
    wind()
    copy(("Audio", "Jingles", "Secret2.wav"), "sounds", "entdeckt.wav")
    copy(("Audio", "Musics", "26 - Lost Village.ogg"), "music", "dorf.ogg")
    copy(("Audio", "Musics", "21 - Dungeon.ogg"), "music", "keller.ogg")


if __name__ == "__main__":
    village()
    monsters()
    items()
    cellar()
    sounds()
