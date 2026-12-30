class_name Weltkarte
extends RefCounted
## Was auf der Weltkarte steht: Gebiete, Orte mit ihren Kisten und Endgegnern, und
## welches Ziel als Nächstes dran ist. Das Bild dazu malt tools/make_karte.py,
## gezeigt wird alles von scenes/ui/map_panel.gd.

## So liegt das Kartenbild: linke obere Ecke in Feldern, Kartenpixel pro Feld.
const ORIGIN := Vector2(-40, -32)
const SCALE := 3.0
const TILE := 16.0

## Symbole in assets/ui/karten_symbole.png.
enum Icon { LAGER, HOEHLE, GLUT, GUTSHAUS, FEUER, AMBOSS, GEISTERKOENIG, FLAMMENFUERST, RAEUBERKOENIG }

const TESTFIELD := "TestField"
const CAVE_CHESTS := ["Kiste1", "Kiste2", "Kiste3", "Kiste4", "Kiste5", "Kiste6", "KisteR"]

## Gebiete: `area` in Feldern, `flag` = entdeckt (leer = von Anfang an bekannt).
const REGIONS := [
	{"id": "wiese", "title": "Wiese", "area": Rect2(-16, 0, 56, 24), "flag": "", "label": Vector2(20, 18.5),
		"level": TESTFIELD, "chests": ["TruheKlein", "TruheWeg", "TruheGross", "TruheSchild", "TruheMuenzen"]},
	{"id": "dorf", "title": "Verlassenes Dorf", "area": Rect2(40, -6, 60, 36), "flag": "gebiet:dorf", "label": Vector2(71, 27.5),
		"level": TESTFIELD, "chests": ["TruheFriedhof", "TruheAcker", "TruhePilzgarten", "TruheGutshof", "TruheVersteck"]},
]

## Noch unbekannte Gegenden. Die Wolken bleiben, bis es sie gibt.
const UNKNOWN := [
	{"at": Vector2(52, -18), "text": "Schneeberge im Norden. Noch führt kein Weg hinauf."},
	{"at": Vector2(118, 10), "text": "Das Land hinter dem Geröll. Wer weiß, was dort lebt."},
	{"at": Vector2(44, 44), "text": "Im Süden flimmert heißer Sand. Noch unerreichbar."},
]

## Orte: `at` in Feldern, `region` = in diesem Gebiet.
const PLACES := [
	{"id": "lager", "title": "Lager", "icon": Icon.LAGER, "at": Vector2(-7, 8.5), "region": "wiese",
		"text": "Händler, Zaubermeister und ein Lagerfeuer"},
	{"id": "tropfstein", "title": "Tropfsteinhöhle", "icon": Icon.HOEHLE, "at": Vector2(35.5, 7), "region": "wiese",
		"level": "Tropfsteinhoehle", "chests": CAVE_CHESTS, "boss": "Geisterkönig", "face": Icon.GEISTERKOENIG},
	{"id": "glut", "title": "Gluthöhle", "icon": Icon.GLUT, "at": Vector2(4.75, 5.5), "region": "wiese",
		"level": "Gluthoehle", "chests": CAVE_CHESTS, "boss": "Flammenfürst", "face": Icon.FLAMMENFUERST,
		"needs": "boss:Tropfsteinhoehle", "locked": "Versiegelt, solange der Geisterkönig lebt"},
	{"id": "feuer", "title": "Lagerfeuer im Dorf", "icon": Icon.FEUER, "at": Vector2(56.5, 8), "region": "dorf",
		"text": "Hier kannst du ausruhen und speichern"},
	{"id": "schmied", "title": "Schmied", "icon": Icon.AMBOSS, "at": Vector2(73, 21.5), "region": "dorf",
		"text": "Schärft Waffen und verstärkt Schilde", "needs": "schmied:frei", "locked": "Waschbären halten ihn im Käfig fest"},
	{"id": "keller", "title": "Räuberkeller", "icon": Icon.GUTSHAUS, "at": Vector2(87, 3.5), "region": "dorf",
		"level": "Raeuberkeller", "chests": CAVE_CHESTS, "boss": "Räuberkönig", "face": Icon.RAEUBERKOENIG},
]


## Punkt auf dem Kartenbild für eine Stelle in der Welt (Pixel).
static func spot(world: Vector2) -> Vector2:
	return (world / TILE - ORIGIN) * SCALE


static func spot_of_tile(tile: Vector2) -> Vector2:
	return (tile - ORIGIN) * SCALE


static func place(id: String) -> Dictionary:
	for entry: Dictionary in PLACES:
		if entry["id"] == id:
			return entry
	return {}


static func region(id: String) -> Dictionary:
	for entry: Dictionary in REGIONS:
		if entry["id"] == id:
			return entry
	return {}


static func is_known(entry: Dictionary) -> bool:
	if entry.has("region"):
		return is_known(region(entry["region"]))
	return GameState.has_flag(str(entry.get("flag", "")))


static func boss_beaten(entry: Dictionary) -> bool:
	return entry.has("boss") and GameState.has_flag("boss:" + str(entry["level"]))


## Wie viele Kisten an diesem Ort schon offen sind: (geöffnet, alle).
static func chests(entry: Dictionary) -> Vector2i:
	var opened := 0
	var keys: Array = entry.get("chests", [])
	for key: String in keys:
		if GameState.opened_chests.has("%s/%s" % [entry["level"], key]):
			opened += 1
	return Vector2i(opened, keys.size())


## Wo die Figur auf der Karte steht. In einer Höhle ist das ihr Eingang.
static func player_spot(level_name: String, position: Vector2) -> Vector2:
	for entry: Dictionary in PLACES:
		if entry.get("level", "") == level_name:
			return spot_of_tile(entry["at"])
	return spot(position)


## Was als Nächstes zu tun ist: {text, at}. `at` fehlt, wenn es keinen Ort gibt.
static func goal() -> Dictionary:
	var flags := func(flag: String) -> bool: return GameState.has_flag(flag)
	if not flags.call("boss:Tropfsteinhoehle"):
		return {"text": "Besiege den Geisterkönig in der Tropfsteinhöhle", "at": place("tropfstein")["at"]}
	if not flags.call("boss:Gluthoehle"):
		return {"text": "Die Gluthöhle ist offen. Besiege den Flammenfürst", "at": place("glut")["at"]}
	if not flags.call("gebiet:dorf"):
		return {"text": "Folge dem Weg nach Osten in den dunklen Wald", "at": Vector2(40, 11)}
	if not flags.call("dornen:dorf"):
		return {"text": "Brenne die Dornen im Wald mit Feuer weg", "at": Vector2(49.5, 11)}
	if not flags.call("schmied:frei"):
		return {"text": "Im Dorf hält man den Schmied gefangen", "at": place("schmied")["at"]}
	if not flags.call("boss:Raeuberkeller"):
		return {"text": "Der Räuberkönig haust unter dem Gutshaus", "at": place("keller")["at"]}
	for entry: Dictionary in REGIONS + PLACES:
		var count := chests(entry)
		if count.x < count.y:
			return {"text": "Fast geschafft! Noch %d Kisten in: %s" % [count.y - count.x, entry["title"]] if count.y - count.x > 1
				else "Fast geschafft! Noch eine Kiste in: %s" % entry["title"],
				"at": entry.get("at", entry.get("label"))}
	return {"text": "Alles gefunden! Bald geht es hinter dem Geröll weiter"}
