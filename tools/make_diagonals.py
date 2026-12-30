"""Zeichnet die schrägen Ansichten der Spielfigur.

Das Grafikpaket kennt nur unten, oben, links und rechts. Die schrägen Ansichten
entstehen aus der Seitenansicht: Schräg nach unten bekommt sie ein zweites,
schmaleres Auge, schräg nach oben sieht man den Hinterkopf und nur noch ein
Stück vom Stirnband.

Aufruf im Projektordner (braucht Pillow):
  python tools/make_diagonals.py

Ergebnis: <name>_schraeg.png mit den Spalten unten-links, unten-rechts,
oben-links, oben-rechts. Jede Zeile ist ein Bild der Animation.
Danach tools/generate_sprite_frames.gd starten.
"""
from PIL import Image, ImageOps

FOLDER = "assets/characters/hero/"
CELL = 32
LEFT = 2  # Spalte der Seitenansicht
SHEETS = {"idle": 4, "walk": 4, "attack": 4, "hit": 2}

COLORS = {
    "A": (20, 27, 27, 255),     # Umriss
    "B": (209, 75, 52, 255),    # Stirnband
    "C": (143, 62, 86, 255),    # Augenbrauen
    "D": (121, 184, 206, 255),  # Tuch, hell
    "E": (200, 150, 107, 255),  # Gürtel
    "F": (84, 135, 137, 255),   # Tuch, dunkel
    "G": (74, 82, 112, 255),    # Schatten
    "H": (239, 145, 79, 255),   # Haut
    "I": (252, 226, 202, 255),  # Gürtelschnalle
    "J": (242, 234, 241, 255),  # aufgerissene Augen
}

# Das gedrehte Gesicht, Zeile für Zeile ab der Augenbraue.
FRONT = ["ACDDDDCCD", "ABABBAABG", "ABHHHHHBG", "ADDDDDDDF"]
FRONT_WIDE = ["ACDDDDCCD", "AJJBBJJJG", "AAJHHJAJG", "AJJHHJJJG", "ADDDDDDDF"]
BACK = ["AFDDDDDDD", "ABGFFFFFF", "ABGFFFFFF", "AFFFFFFFF"]
BACK_WIDE = ["AFDDDDDDD", "ABGFFFFFF", "ABGFFFFFF", "AFFFFFFFF", "AFFFFFFFF"]


def find_face(img):
    """Linke obere Ecke des Gesichts und ob die Augen aufgerissen sind."""
    def at(x, y, letter):
        return img.getpixel((x, y)) == COLORS[letter]
    for y in range(CELL):
        for x in range(2, CELL - 4):
            if at(x - 1, y, "A") and at(x, y, "B"):
                if at(x + 1, y, "A") and at(x + 2, y, "A") and at(x + 3, y, "B"):
                    return x - 2, y - 1, False
                if at(x + 1, y, "J") and at(x + 2, y, "A") and at(x + 3, y, "J"):
                    return x - 2, y - 2, True
    raise ValueError("kein Gesicht gefunden")


def stamp(img, left, top, rows):
    for dy, row in enumerate(rows):
        for dx, letter in enumerate(row):
            img.putpixel((left + dx, top + dy), COLORS[letter])


def front_view(side):
    out = side.copy()
    left, top, wide = find_face(side)
    stamp(out, left, top, FRONT_WIDE if wide else FRONT)
    return out


def back_view(side):
    out = side.copy()
    left, top, wide = find_face(side)
    stamp(out, left, top, BACK_WIDE if wide else BACK)
    # Gürtelschnalle und helles Kinn sieht man von hinten nicht.
    for y in range(top + 1, CELL):
        for x in range(CELL):
            if out.getpixel((x, y)) == COLORS["I"]:
                out.putpixel((x, y), COLORS["E"])
            elif out.getpixel((x, y)) == COLORS["D"]:
                out.putpixel((x, y), COLORS["F"])
    return out


def main():
    for name, count in SHEETS.items():
        sheet = Image.open(FOLDER + name + ".png").convert("RGBA")
        out = Image.new("RGBA", (CELL * 4, CELL * count))
        for row in range(count):
            side = sheet.crop((LEFT * CELL, row * CELL, (LEFT + 1) * CELL, (row + 1) * CELL))
            front, back = front_view(side), back_view(side)
            for column, img in enumerate([front, ImageOps.mirror(front), back, ImageOps.mirror(back)]):
                out.paste(img, (column * CELL, row * CELL))
        out.save(FOLDER + name + "_schraeg.png")
        print(name + "_schraeg.png", out.size)


if __name__ == "__main__":
    main()
