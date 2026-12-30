"""Baut die Karten der Höhlen und des Räuberkellers und schreibt die Szenen
scenes/levels/tropfsteinhoehle.tscn, gluthoehle.tscn und raeuberkeller.tscn.

Aufruf:  python tools/make_caves.py
Achtung: überschreibt die Szenen. Die Bedeutung der Zeichen steht in
scenes/levels/dungeon.gd.
"""
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class Cave:
    def __init__(self, width, height, seed):
        self.w, self.h = width, height
        self.g = [["#"] * width for _ in range(height)]
        self.rnd = random.Random(seed)

    def room(self, x, y, w, h, rough=2):
        """Rechteckiger Raum mit unregelmäßig abgerundeten Ecken."""
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.g[yy][xx] = "."
        for cx, cy, dx, dy in ((x, y, 1, 1), (x + w - 1, y, -1, 1), (x, y + h - 1, 1, -1), (x + w - 1, y + h - 1, -1, -1)):
            n = self.rnd.randint(max(rough - 1, 0), rough)
            for i in range(n):
                for k in range((n - i) * (2 if w > 10 else 1)):
                    self.g[cy + dy * i][cx + dx * k] = "#"

    def tunnel(self, *points, width=3):
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            for yy in range(min(y1, y2), min(max(y1, y2) + width, self.h)):
                for xx in range(min(x1, x2), max(x1, x2) + width):
                    self.g[yy][xx] = "."

    def pit(self, x, y, w, h, rough=1):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                corner = (xx in (x, x + w - 1)) and (yy in (y, y + h - 1))
                if not (rough and corner and w > 2 and h > 2):
                    self.g[yy][xx] = "~"

    def rock(self, x, y, w, h):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.g[yy][xx] = "#"

    def put(self, what, *cells):
        for x, y in cells:
            around = [self.g[min(y + 1, self.h - 1)][x], self.g[y - 1][x], self.g[y][x - 1], self.g[y][x + 1]]
            if self.g[y][x] == "#" and "." in around:
                self.g[y][x] = "."  # abgerundete Ecke wieder öffnen
            assert self.g[y][x] == ".", "Feld %d,%d ist nicht frei (%s) fuer %s" % (x, y, self.g[y][x], what)
            self.g[y][x] = what

    def text(self):
        return "\n".join("".join(r) for r in self.g)

    def check(self, start, goals):
        """Ist alles zu Fuß erreichbar? (Türen und brüchige Wände zählen als offen.)"""
        seen, todo = {start}, [start]
        while todo:
            x, y = todo.pop()
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n not in seen and n[1] < self.h and self.g[n[1]][n[0]] not in "#~koP123456789":
                    seen.add(n)
                    todo.append(n)
        for y, row in enumerate(self.g):
            for x, c in enumerate(row):
                if c in goals:
                    near = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1), (x, y)]
                    assert any(n in seen for n in near), "nicht erreichbar: %s bei %d,%d" % (c, x, y)


def tropfsteinhoehle():
    c = Cave(74, 50, 5)
    # Eingang mit Lagerfeuer
    c.room(4, 37, 13, 8)
    c.tunnel((9, 45), (9, 48))
    c.put("E", (9, 49), (10, 49), (11, 49))
    c.put("F", (13, 40))
    c.put("k", (5, 40), (15, 43))
    c.put("o", (6, 38), (14, 38))
    # Große Halle mit See
    c.tunnel((9, 31), (9, 37))
    c.room(3, 19, 21, 13)
    c.pit(10, 23, 7, 4)
    c.put("k", (4, 24), (18, 21), (13, 29))
    c.put("1", (5, 22))
    c.put("b", (8, 21), (19, 27))
    c.put("s", (7, 27), (18, 24))
    c.put("o", (21, 21), (22, 22), (5, 30), (22, 29))
    # Nische mit Münzen im Norden
    c.tunnel((17, 14), (17, 19))
    c.room(13, 9, 9, 6, 1)
    c.put("2", (15, 11))
    c.put("u", (18, 12))
    c.put("k", (20, 10))
    c.put("o", (13, 13), (14, 13))
    # Kreuzung
    c.tunnel((23, 24), (30, 24))
    c.room(30, 18, 15, 12)
    c.pit(39, 20, 4, 4)
    c.put("k", (32, 20), (36, 27))
    c.put("u", (36, 22))
    c.put("i", (41, 26))
    c.put("b", (33, 26))
    c.put("o", (31, 28), (43, 28))
    # Spinnennest im Süden: Kampfraum mit Schlüssel
    c.tunnel((36, 30), (36, 35))
    c.put("G", (36, 33), (37, 33), (38, 33))
    c.room(28, 36, 19, 10)
    c.rock(33, 40, 2, 2)
    c.rock(41, 40, 2, 2)
    c.put("A", (37, 38))
    c.put("s", (31, 39), (44, 39), (31, 43), (44, 43), (37, 42))
    c.put("u", (38, 44))
    c.put("3", (37, 44))
    c.put("k", (30, 41), (45, 41))
    c.put("o", (34, 44), (41, 44))
    # Stachelgang nach Osten, dahinter ein Schild
    c.tunnel((45, 24), (53, 24))
    c.put("^", (47, 24), (47, 25), (47, 26), (50, 24), (50, 25), (50, 26))
    c.room(54, 20, 14, 10)
    c.pit(58, 22, 5, 5)
    c.put("i", (64, 23), (57, 28))
    c.put("4", (65, 25))
    c.put("k", (56, 21), (65, 28))
    c.put("o", (64, 21), (55, 27))
    # Geheimraum hinter der brüchigen Wand (über der großen Halle)
    c.room(3, 10, 8, 5, 1)
    c.tunnel((6, 15), (6, 18), width=1)
    c.put("X", (6, 18))
    c.put("6", (6, 11))
    c.put("k", (4, 13))
    c.put("o", (9, 12), (8, 13))
    # Tor im Norden, dahinter der Zyklop
    c.tunnel((36, 11), (36, 18))
    c.put("D", (36, 16), (37, 16), (38, 16))
    c.room(29, 3, 17, 10)
    c.put("z", (37, 6))
    c.put("u", (32, 9), (42, 9))
    c.put("5", (31, 5))
    c.put("k", (34, 4), (43, 5))
    c.put("o", (44, 9), (30, 10), (33, 4))
    # Ruheraum vor dem Endgegner
    c.tunnel((45, 7), (49, 7))
    c.room(49, 5, 8, 7, 1)
    c.put("F", (53, 8))
    c.put("k", (50, 6), (55, 10))
    c.put("o", (55, 6), (50, 10))
    c.tunnel((56, 7), (59, 7))
    c.put("G", (58, 7), (58, 8), (58, 9))
    # Thronsaal
    c.room(59, 2, 14, 14, 3)
    c.put("B", (66, 7))
    c.put("R", (66, 6))
    c.put("T", (66, 12))
    c.put("k", (62, 4), (70, 4), (61, 13), (71, 13))
    return c


def gluthoehle():
    c = Cave(80, 54, 11)
    # Eingang unten in der Mitte
    c.room(33, 41, 14, 8)
    c.tunnel((39, 49), (39, 51))
    c.put("E", (39, 53), (40, 53), (41, 53))
    c.put("F", (36, 44))
    c.put("k", (34, 46), (45, 43))
    c.put("o", (44, 46), (43, 47), (35, 47))
    # Lavasee mit Brücke
    c.tunnel((39, 35), (39, 41))
    c.room(27, 21, 26, 15)
    c.pit(29, 26, 10, 5)
    c.pit(42, 26, 9, 5)
    c.put("f", (33, 23), (47, 33))
    c.put("g", (40, 24), (46, 23), (31, 33))
    c.put("k", (28, 24), (51, 24))
    c.put("o", (29, 34), (50, 34), (30, 22))
    c.put("1", (49, 22))
    # Westflügel: Stachelgang, dann Kampfraum mit Schlüssel
    c.tunnel((18, 31), (27, 31))
    c.put("^", (21, 31), (21, 32), (21, 33), (24, 31), (24, 32), (24, 33))
    c.room(3, 26, 15, 13)
    c.pit(9, 31, 3, 3, 0)
    c.put("G", (18, 31), (18, 32), (18, 33))
    c.put("A", (14, 29))
    c.put("z", (6, 32))
    c.put("g", (5, 28), (5, 36), (14, 36))
    c.put("f", (10, 28))
    c.put("2", (10, 36))
    c.put("k", (4, 30), (15, 35))
    c.put("o", (7, 37), (12, 27))
    # Ostflügel: Inseln in der Lava, dahinter der Goldschild
    c.tunnel((53, 31), (58, 31))
    c.room(59, 22, 18, 17)
    c.pit(62, 25, 5, 5)
    c.pit(69, 25, 5, 5)
    c.pit(62, 32, 5, 5)
    c.pit(69, 32, 5, 5)
    c.put("^", (67, 27), (68, 27), (67, 34), (68, 34))
    c.put("f", (64, 31), (75, 31), (67, 23))
    c.put("u", (72, 23), (72, 37))
    c.put("3", (75, 24))
    c.put("4", (75, 36))
    c.put("k", (60, 24), (60, 36))
    c.put("o", (67, 37), (74, 37), (61, 23))
    # Tor im Norden, dahinter die Wächterhalle
    c.tunnel((39, 15), (39, 21))
    c.put("D", (39, 18), (40, 18), (41, 18))
    c.room(31, 5, 19, 11)
    c.rock(36, 8, 2, 2)
    c.rock(43, 8, 2, 2)
    c.put("z", (34, 7), (46, 7))
    c.put("g", (40, 7), (34, 12), (46, 12))
    c.put("u", (40, 11))
    c.put("k", (32, 10), (48, 10))
    c.put("o", (33, 14), (47, 14))
    c.put("5", (40, 5))
    # Geheimraum über der Halle im Westen
    c.room(5, 18, 8, 4, 1)
    c.tunnel((8, 22), (8, 25), width=1)
    c.put("X", (8, 25))
    c.put("6", (8, 19))
    c.put("k", (11, 20))
    c.put("o", (6, 20), (10, 19))
    # Ruheraum vor dem Endgegner
    c.tunnel((24, 9), (31, 9))
    c.room(19, 7, 7, 7, 1)
    c.put("F", (22, 9))
    c.put("k", (20, 12))
    c.put("o", (24, 8), (24, 12))
    c.tunnel((16, 9), (19, 9))
    c.put("G", (17, 9), (17, 10), (17, 11))
    # Feuersaal
    c.room(1, 2, 15, 13, 3)
    c.put("B", (7, 7))
    c.put("R", (7, 6))
    c.put("T", (7, 11))
    c.put("k", (3, 4), (13, 4), (3, 12), (13, 12))
    return c


def raeuberkeller():
    c = Cave(84, 56, 17)
    # Treppe vom Gutshaus, mit Lagerfeuer
    c.room(36, 45, 13, 7, 1)
    c.tunnel((41, 52), (41, 53))
    c.put("E", (41, 55), (42, 55), (43, 55))
    c.put("F", (39, 48))
    c.put("k", (37, 46), (47, 46))
    c.put("o", (47, 50), (46, 50), (37, 50))
    # Vorratskeller mit Pulverfässern
    c.tunnel((41, 41), (41, 45))
    c.room(26, 30, 31, 11, 1)
    c.rock(33, 34, 2, 2)
    c.rock(41, 34, 3, 2)
    c.rock(50, 34, 2, 2)
    c.put("P", (31, 33), (37, 38), (47, 32), (53, 38), (38, 31))
    c.put("w", (30, 37), (46, 36), (54, 33))
    c.put("h", (36, 33))
    c.put("1", (55, 31))
    c.put("k", (27, 33), (39, 33), (48, 39))
    c.put("o", (28, 39), (29, 39), (55, 39), (27, 31), (34, 31), (45, 31))
    # Pilzkeller im Westen
    c.tunnel((19, 35), (26, 35))
    c.room(4, 28, 15, 14)
    c.put("p", (9, 32), (14, 33), (7, 38), (14, 39), (11, 36))
    c.put("m", (8, 35))
    c.put("h", (15, 36))
    c.put("2", (6, 30))
    c.put("k", (5, 34), (17, 31))
    c.put("o", (16, 40), (8, 29), (12, 40))
    # Geheimraum darüber, hinter der brüchigen Wand
    c.room(6, 20, 8, 5, 1)
    c.tunnel((9, 25), (9, 27), width=1)
    c.put("X", (9, 27))
    c.put("6", (9, 21))
    c.put("k", (12, 22))
    c.put("o", (7, 22), (11, 24))
    # Alter Kanal im Osten: grüne Brühe, Stege in der Mitte
    c.tunnel((57, 35), (62, 35))
    c.room(62, 26, 20, 19, 1)
    c.pit(66, 28, 3, 6, 0)
    c.pit(66, 38, 3, 5, 0)
    c.pit(74, 28, 3, 6, 0)
    c.pit(74, 38, 3, 5, 0)
    c.put("^", (66, 35), (67, 35), (68, 35), (74, 36), (75, 36), (76, 36))
    c.put("h", (71, 30), (71, 41), (79, 31))
    c.put("m", (71, 36))
    c.put("w", (79, 39))
    c.put("P", (78, 35), (64, 32))
    c.put("3", (80, 42))
    c.put("k", (63, 28), (80, 28), (70, 43))
    c.put("o", (64, 43), (63, 42), (79, 28))
    # Schatzkammer: Hier rennt der goldene Waschbär mit dem Schlüssel im Kreis
    c.tunnel((41, 23), (41, 30))
    c.room(28, 9, 29, 14, 1)
    c.rock(32, 12, 5, 3)
    c.rock(32, 18, 5, 2)
    c.rock(40, 12, 5, 3)
    c.rock(40, 18, 5, 2)
    c.rock(48, 12, 5, 3)
    c.rock(48, 18, 5, 2)
    c.put("K", (42, 10))
    c.put("w", (30, 16), (54, 16))
    c.put("4", (30, 10))
    c.put("k", (38, 16), (46, 16))
    c.put("o", (29, 21), (30, 21), (55, 21), (54, 21), (55, 10), (42, 21))
    # Kerker: Kampfraum
    c.tunnel((57, 14), (62, 14))
    c.put("G", (59, 14), (59, 15), (59, 16))
    c.room(62, 8, 17, 14, 1)
    c.rock(67, 12, 2, 2)
    c.rock(73, 12, 2, 2)
    c.rock(67, 17, 2, 2)
    c.rock(73, 17, 2, 2)
    c.put("A", (65, 15))
    c.put("w", (70, 10), (76, 15), (70, 20))
    c.put("m", (71, 15))
    c.put("h", (65, 10), (76, 20))
    c.put("5", (77, 10))
    c.put("k", (63, 9), (77, 18))
    # Tor im Westen, Ruheraum
    c.tunnel((24, 14), (28, 14))
    c.put("D", (26, 14), (26, 15), (26, 16))
    c.room(17, 11, 7, 8, 1)
    c.put("F", (21, 13))
    c.put("k", (18, 17))
    c.put("o", (22, 17), (21, 17), (18, 12))
    # Thronsaal des Räuberkönigs
    c.tunnel((16, 13), (17, 13))
    c.put("G", (16, 13), (16, 14), (16, 15))
    c.room(1, 2, 15, 16, 2)
    c.put("B", (8, 7))
    c.put("R", (8, 5))
    c.put("T", (8, 12))
    c.put("k", (3, 4), (13, 4), (2, 14), (12, 16))
    return c


THEMES = {
    "tropfsteinhoehle": {
        "node": "Tropfsteinhoehle", "title": "Tropfsteinhöhle", "subtitle": "Irgendwo hier unten spukt es.",
        "tiles": "hoehle", "crystal": "kristall_blau", "color": "Color(0.45, 0.8, 1, 1)", "boss": "geisterkoenig",
        "dark": "Color(0.03, 0.03, 0.1, 0.82)", "glow": "false", "exit": "eingang:EingangTropfstein", "music": "tropfstein", "air": 2,
        "chests": {
            "1": {"item": "weapons/stahlschwert"},
            "2": {"coins": 20},
            "3": {"key": True},
            "4": {"item": "armor/eisenschild"},
            "5": {"item": "weapons/sai"},
            "6": {"heart": True},
            "R": {"item": "weapons/geisterklinge", "big": True},
        },
    },
    "gluthoehle": {
        "node": "Gluthoehle", "title": "Gluthöhle", "subtitle": "Vorsicht, heiß!",
        "tiles": "glut", "crystal": "kristall_rot", "color": "Color(1, 0.6, 0.3, 1)", "boss": "flammenfuerst",
        "dark": "Color(0.09, 0.02, 0.03, 0.74)", "glow": "true", "exit": "eingang:EingangGlut", "music": "glut", "air": 3,
        "chests": {
            "1": {"item": "weapons/lanze"},
            "2": {"key": True},
            "3": {"item": "armor/goldschild"},
            "4": {"coins": 35},
            "5": {"item": "weapons/kriegshammer"},
            "6": {"heart": True},
            "R": {"item": "weapons/glutklinge", "big": True},
        },
    },
}

THEMES["raeuberkeller"] = {
    "node": "Raeuberkeller", "title": "Räuberkeller", "subtitle": "Halte deine Münzen fest!",
    "tiles": "keller", "crystal": "camp/laterne", "color": "Color(1, 0.78, 0.42, 1)", "boss": "raeuberkoenig",
    "dark": "Color(0.05, 0.03, 0.08, 0.78)", "glow": "false", "exit": "eingang:EingangKeller", "place": "Verlassenes Dorf",
    "music": "keller", "air": 2,
    "chests": {
        "1": {"coins": 30},
        "2": {"coins": 15, "wissen": 12},
        "3": {"item": "armor/runenschild"},
        "4": {"coins": 45},
        "5": {"coins": 20, "wissen": 25},
        "6": {"heart": True},
        "R": {"item": "weapons/koenigsklaue", "big": True},
    },
}


def scene(name, cave):
    t = THEMES[name]
    ext = [
        ("Script", "res://scenes/levels/dungeon.gd", "script"),
        ("PackedScene", "res://scenes/player/player.tscn", "player"),
        ("PackedScene", "res://scenes/ui/hud.tscn", "hud"),
        ("Texture2D", "res://assets/tilesets/%s.png" % t["tiles"], "tiles"),
        ("Texture2D", "res://assets/props/%s.png" % t["crystal"], "crystal"),
        ("PackedScene", "res://scenes/monsters/%s.tscn" % t["boss"], "boss"),
    ]
    chests = []
    for number, content in t["chests"].items():
        parts = []
        for key, value in content.items():
            if key == "item":
                ident = "item_" + number
                ext.append(("Resource", "res://data/%s.tres" % value, ident))
                parts.append('"item": ExtResource("%s")' % ident)
            else:
                parts.append('"%s": %s' % (key, str(value).lower()))
        chests.append('"%s": {%s}' % (number, ", ".join(parts)))
    out = ["[gd_scene load_steps=%d format=3]\n" % (len(ext) + 1)]
    out += ['[ext_resource type="%s" path="%s" id="%s"]' % e for e in ext]
    out += ["", '[node name="%s" type="Node2D" groups=["level"]]' % t["node"],
            'script = ExtResource("script")',
            'map = "%s"' % cave.text(),
            'tiles = ExtResource("tiles")',
            "chests = {%s}" % ", ".join(chests),
            'boss_scene = ExtResource("boss")',
            'crystal_texture = ExtResource("crystal")',
            "crystal_color = " + t["color"],
            "pit_glows = " + t["glow"],
            "dark = " + t["dark"],
            'exit_spawn = "%s"' % t["exit"],
            'exit_place = "%s"' % t.get("place", "Wiese"),
            'title = "%s"' % t["title"],
            'subtitle = "%s"' % t["subtitle"],
            'music = &"%s"' % t["music"],
            "ambience = %d" % t["air"],
            "", '[node name="Bodendeko" type="Node2D" parent="."]', "z_index = -2",
            "", '[node name="Entities" type="Node2D" parent="."]', "y_sort_enabled = true",
            "", '[node name="Player" parent="Entities" instance=ExtResource("player")]',
            "", '[node name="HUD" parent="." instance=ExtResource("hud")]', ""]
    with open(os.path.join(ROOT, "scenes", "levels", name + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))


def main():
    for name, build, start in (("tropfsteinhoehle", tropfsteinhoehle, (10, 47)), ("gluthoehle", gluthoehle, (40, 51)),
                               ("raeuberkeller", raeuberkeller, (42, 53))):
        cave = build()
        cave.check(start, "123456RTBFGDXA" + "bsuizfgwmphK")
        print(cave.text(), "\n")
        scene(name, cave)


if __name__ == "__main__":
    main()
