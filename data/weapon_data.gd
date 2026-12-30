class_name WeaponData
extends ItemData
## Ein Schwert. Neue Schwerter anlegen: im Godot-Editor Rechtsklick auf
## data/weapons → „Neu“ → „Ressource…“ → WeaponData, dann Werte eintragen.
##
## Richtwerte: Schleim 12 Leben, Fledermaus 8, Totenkopf 16, Zyklop 46,
## Riesenschleim 60, Waschbär 24, Maulwurf 34, Geisterkönig 300,
## Flammenfürst 600, Räuberkönig 850.
## Kurzschwert 3 Schaden → Schleim braucht 4 Treffer.

## Verzauberung: Feuer lässt Monster brennen, Eis bremst sie.
enum Element { NONE, FEUER, EIS }

## Besondere Kraft mancher Waffen (meist Beute der Endgegner).
enum Special {
	NONE,
	GEISTERWELLE,  ## Jeder Schlag schickt eine Welle los, die weit fliegt.
	FLAMMENSTOSS,  ## Jeder Treffer explodiert und trifft alle daneben.
	RUNDUMSCHLAG,  ## Trifft alles rund um die Figur auf einmal.
	LEBENSRAUB,    ## Alle paar Treffer kommt ein Lebenspunkt zurück.
}

const SPECIAL_NAMES := ["", "Geisterwelle", "Flammenstoß", "trifft ringsum", "heilt beim Treffen"]
const ELEMENT_COLORS := [Color.WHITE, Color("ff9a3c"), Color("8fe3ff")]

@export var damage := 3
## Wartezeit zwischen zwei Schlägen in Sekunden (kleiner = schneller).
@export var cooldown := 0.3
## Wie weit vor der Figur das Schwert trifft (in Pixeln).
@export var reach := 12.0
@export var element: Element = Element.NONE
@export var special: Special = Special.NONE


## Schaden pro Treffer. Jede Verzauberungsstufe gibt einen Punkt dazu, jede
## Stufe beim Schmied zwei.
func total_damage() -> int:
	return damage + enchant_level + forge_level * 2


## So viel Schaden macht die besondere Kraft: gut die Hälfte eines Treffers.
func special_damage() -> int:
	return ceili(total_damage() * 0.55) if special in [Special.GEISTERWELLE, Special.FLAMMENSTOSS] else 0


## Text für die Werte-Liste, z. B. „Geisterwelle, 5“.
func special_label() -> String:
	return SPECIAL_NAMES[special] + (", %d" % special_damage() if special_damage() > 0 else "")


## Feuer: so viel Schaden macht das Brennen nach einem Treffer insgesamt.
func burn_damage() -> int:
	return enchant_level + 1 if element == Element.FEUER else 0


## Eis: so viele Sekunden ist ein getroffenes Monster langsamer.
func slow_time() -> float:
	return 0.5 + enchant_level * 0.5 if element == Element.EIS else 0.0


## Farbe für Schwung und Schadenszahl: Element, sonst Seltenheit.
func hit_color() -> Color:
	return rarity_color() if element == Element.NONE else ELEMENT_COLORS[element]


## So lange dauert ein Schwung. Schwere Schwerter schwingen langsamer.
func swing_time() -> float:
	return clampf(cooldown * 0.66, 0.14, 0.3)


func speed_label() -> String:
	if cooldown <= 0.18:
		return "Sehr schnell"
	if cooldown <= 0.25:
		return "Schnell"
	if cooldown <= 0.34:
		return "Normal"
	if cooldown <= 0.45:
		return "Langsam"
	return "Sehr langsam"


func reach_label() -> String:
	if reach < 11.5:
		return "Kurz"
	if reach <= 12.5:
		return "Normal"
	if reach <= 15.5:
		return "Lang"
	return "Sehr lang"
