"""Erzeugt die selbst gezeichneten Pixel-Grafiken für Menüs und Wissen.

Aufruf (Pillow muss installiert sein):
    python tools/make_ui_assets.py

Schreibt nach assets/ui/ und assets/items/. Die Bilder sind klein und
pixelgenau. Wer sie im Grafikprogramm nachbessert, sollte dieses Skript
danach nicht mehr ausführen.
"""
import math
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets", "ui")
ITEMS = os.path.join(ROOT, "assets", "items")

CLEAR = (0, 0, 0, 0)
OUTLINE = (16, 12, 22, 255)


def save(img: Image.Image, folder: str, name: str) -> None:
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name)
    img.save(path)
    print("geschrieben:", os.path.relpath(path, ROOT))


def is_corner(x: int, y: int, w: int, h: int) -> bool:
    return (x in (0, w - 1)) and (y in (0, h - 1))


def panel() -> Image.Image:
    """Fensterrahmen: dunkler Rand, goldene Leiste mit Licht und Schatten, dunkle Fläche."""
    w = h = 12
    img = Image.new("RGBA", (w, h), CLEAR)
    light, dark = (242, 194, 122, 255), (176, 112, 58, 255)
    fill = (36, 29, 48, 246)
    for y in range(h):
        for x in range(w):
            ring = min(x, y, w - 1 - x, h - 1 - y)
            if ring == 0:
                c = CLEAR if is_corner(x, y, w, h) else OUTLINE
            elif ring == 1:
                if is_corner(x - 1, y - 1, w - 2, h - 2):
                    c = OUTLINE  # abgerundete Ecke
                else:
                    c = light if (y == 1 or x == 1) else dark
            elif ring == 2:
                c = OUTLINE
            else:
                c = fill
            img.putpixel((x, y), c)
    return img


def button(fill, highlight, side, shadow, pressed=False) -> Image.Image:
    """Knopf mit Licht oben und dicker Schattenkante unten (gedrückt: eingedrückt)."""
    w = h = 12
    img = Image.new("RGBA", (w, h), CLEAR)
    for y in range(h):
        for x in range(w):
            ring = min(x, y, w - 1 - x, h - 1 - y)
            if ring == 0:
                c = CLEAR if is_corner(x, y, w, h) else OUTLINE
            elif pressed:
                if y == 1:
                    c = shadow
                elif x in (1, w - 2):
                    c = side
                else:
                    c = fill
            else:
                if y == 1:
                    c = highlight
                elif y >= h - 3:
                    c = shadow
                elif x in (1, w - 2):
                    c = side
                else:
                    c = fill
            img.putpixel((x, y), c)
    return img


def arrow(color, up=True) -> Image.Image:
    img = Image.new("RGBA", (7, 4), CLEAR)
    rows = [(3, 3), (2, 4), (1, 5), (0, 6)]
    for i, (a, b) in enumerate(rows):
        y = i if up else 3 - i
        for x in range(a, b + 1):
            img.putpixel((x, y), color)
    return img


def wissen_orb() -> Image.Image:
    """Leuchtende Wissens-Kugel, 4 Bilder à 10x10 (Schimmern)."""
    size = 10
    frames = 4
    img = Image.new("RGBA", (size * frames, size), CLEAR)
    outline = (24, 52, 86, 255)
    shade = (52, 140, 196, 255)
    bodies = [(110, 214, 236, 255), (120, 222, 242, 255), (156, 236, 248, 255), (120, 222, 242, 255)]
    white = (255, 255, 255, 255)
    glow = (200, 246, 255, 255)
    for f in range(frames):
        ox = f * size
        body = bodies[f]
        for y in range(size):
            for x in range(size):
                d = math.hypot(x + 0.5 - 5.0, y + 0.5 - 5.0)
                if d <= 3.1:
                    c = shade if (x + y) >= 11 else body
                elif d <= 4.1:
                    c = outline
                else:
                    continue
                img.putpixel((ox + x, y), c)
        # Glanzpunkt oben links
        img.putpixel((ox + 3, 3), white)
        img.putpixel((ox + 4, 3), white if f in (1, 2) else glow)
        img.putpixel((ox + 3, 4), glow)
        # Funkeln abwechselnd an zwei Ecken
        if f == 1:
            for p in [(8, 0), (8, 1), (9, 1), (7, 1), (8, 2)]:
                img.putpixel((ox + p[0], p[1]), glow if p != (8, 1) else white)
        if f == 3:
            for p in [(1, 7), (1, 8), (0, 8), (2, 8), (1, 9)]:
                img.putpixel((ox + p[0], p[1]), glow if p != (1, 8) else white)
    return img


def main() -> None:
    save(panel(), UI, "panel.png")
    save(button((217, 134, 56, 255), (255, 206, 130, 255), (200, 118, 48, 255), (150, 84, 36, 255)), UI, "button_normal.png")
    save(button((188, 110, 42, 255), (255, 206, 130, 255), (170, 98, 38, 255), (128, 70, 30, 255), pressed=True), UI, "button_pressed.png")
    save(button((84, 78, 96, 255), (116, 110, 128, 255), (76, 70, 88, 255), (56, 50, 66, 255)), UI, "button_disabled.png")
    save(arrow((123, 227, 107, 255), up=True), UI, "arrow_up.png")
    save(arrow((255, 107, 107, 255), up=False), UI, "arrow_down.png")
    save(wissen_orb(), ITEMS, "wissen.png")


if __name__ == "__main__":
    main()
