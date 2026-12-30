# Herkunft der Grafiken und Sounds

Alle Dateien unter `assets/` stammen (teils umbenannt) aus dem
**Ninja Adventure Asset Pack** von Pixel-boy und AAA:
https://pixel-boy.itch.io/ninja-adventure-asset-pack

Lizenz: **CC0 1.0** (siehe LICENSE.txt). Die Nutzung ist auch in kommerziellen
Spielen erlaubt, ein Credit ist nicht Pflicht, aber erwünscht. Wir nennen die
Urheber im Abspann.

**Ausnahme, selbst gezeichnet** (mit `tools/make_ui_assets.py`, frei verwendbar):
`assets/ui/panel.png`, `assets/ui/button_*.png`, `assets/ui/arrow_*.png`, `assets/items/wissen.png`.
Mit `tools/make_phase4_assets.py`: `assets/ui/shield.png` (selbst gezeichnet) sowie aus dem Paket
ausgeschnitten oder umgefärbt `assets/props/camp/*`, `assets/items/schild_*.png`,
`assets/items/muenze.png` und `assets/icons/zauber_*.png`.
Mit `tools/make_phase5_assets.py`: `assets/tilesets/hoehle.png`, `assets/tilesets/glut.png` und
`assets/props/eingang_*.png` (selbst gezeichnet) sowie aus dem Paket ausgeschnitten oder umgefärbt
`assets/props/schloss.png`, `stacheln_*.png`, `kristall_*.png`, `krug.png`,
`assets/items/herzkristall.png`, `herz_klein.png` und die beiden legendären Schwerter.

Die Musik in `assets/music/` ist unverändert, nur umbenannt: titel = 1 Adventure Begin, wiese = 35 Adventure,
lager = 33 Calm Village, tropfstein = 40 Crypt, glut = 14 Curse, kampf = 17 Fight, endgegner = 34 Fight,
abspann = 15 Credit Theme, dorf = 26 Lost Village, keller = 21 Dungeon.

Die Kachel-Einstellungen (Kollisionen, Autotiling) in `assets/tilesets/field_tileset.tres`
basieren auf dem Godot-Beispielprojekt, das auf derselben Seite angeboten wird.

## Selbst abgeleitete Bilder

`assets/characters/hero/*_schraeg.png` (schräge Ansichten der Spielfigur) sind mit
`tools/make_diagonals.py` aus den Bildern des Pakets entstanden.

## Version 0.8 (Dorf, Räuberkeller, Weltkarte)

- `tools/make_phase7_assets.py`: aus dem Paket ausgeschnitten oder umgefärbt sind `assets/props/dorf/*`, die neuen
  Monster, der Schmied, `assets/tilesets/keller.png` und die neuen Geräusche. Selbst gezeichnet sind Dornen, Geröll,
  Pulverfass, Wegweiser, Käfig, Sense, Königsklaue, Nebel und das Kartensymbol.
- `tools/make_dorf.py`: `assets/levels/dorf_*.png`, zusammengesetzt aus Kacheln des Pakets und eigener Bodenmalerei.
- `tools/make_karte.py`: `assets/ui/weltkarte.png`, `karten_symbole.png` und `karten_wolke.png`, gemalt aus Teilen des
  Pakets (Weltkarten-Set) und eigenen Zeichnungen.
- `assets/sounds/wind.ogg` ist ein gekürztes Windgeräusch aus dem Paket (Wind2).
