class_name ItemData
extends Resource
## Grundlage für alles, was in die Tasche passt: Schwerter (WeaponData) und
## Schilde (ArmorData).

enum Rarity { GEWOEHNLICH, SELTEN, EPISCH, LEGENDAER }

const RARITY_NAMES := ["Gewöhnlich", "Selten", "Episch", "Legendär"]
const RARITY_COLORS := [Color("e0e0e0"), Color("6cb4ff"), Color("c98bff"), Color("ffcf4a")]
## Höher kann der Zaubermeister nicht verzaubern.
const MAX_ENCHANT := 3
## So viel Wissen kostet die Verzauberung auf +1, +2 und +3.
const ENCHANT_COSTS := [4, 7, 11]
## Beim Schmied: höchste Stufe und Preise in Münzen.
const MAX_FORGE := 3
const FORGE_COSTS := [40, 80, 140]

@export var display_name := "Gegenstand"
## Ein kurzer Satz für die Tasche (passt etwa 30 Zeichen).
@export var description := ""
@export var texture: Texture2D
@export var rarity: Rarity = Rarity.GEWOEHNLICH
## Kaufpreis beim Händler in Münzen. Er selbst zahlt nur die Hälfte.
@export var price := 10
## Verzauberung: +0 bis +3.
@export var enchant_level := 0
## Vom Schmied geschärft oder verstärkt: 0 bis 3.
@export var forge_level := 0
## Aus dieser Datei stammt das Stück (für den Spielstand).
@export var source_path := ""


## Name mit Verzauberung, z. B. „Katana +2“.
func title() -> String:
	return display_name if enchant_level == 0 else "%s +%d" % [display_name, enchant_level]


func rarity_name() -> String:
	return RARITY_NAMES[rarity] + ("" if forge_level == 0 else ", Schmiede %d" % forge_level)


func rarity_color() -> Color:
	return RARITY_COLORS[rarity]


## So viel zahlt der Händler. Verzauberte Stücke sind mehr wert.
func sell_price() -> int:
	return maxi(int(price / 2.0), 1) + enchant_level * 8 + forge_level * 20


func can_enchant() -> bool:
	return enchant_level < MAX_ENCHANT


func can_forge() -> bool:
	return forge_level < MAX_FORGE


func forge_cost() -> int:
	return FORGE_COSTS[forge_level] if can_forge() else 0


func enchant_cost() -> int:
	return ENCHANT_COSTS[enchant_level] if can_enchant() else 0
