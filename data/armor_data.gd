class_name ArmorData
extends ItemData
## Ein Schild. Gibt Schild-Symbole neben den Herzen. Treffer gehen zuerst auf
## den Schild. Wird man eine Weile nicht getroffen, lädt er sich wieder auf.

## So viele Schild-Symbole gibt es (eins hält so viel aus wie ein Herz).
@export var shields := 1

const POINTS_PER_SHIELD := 4


## Schildpunkte insgesamt. Jede Stufe beim Schmied gibt ein halbes Symbol dazu.
func shield_points() -> int:
	return shields * POINTS_PER_SHIELD + forge_level * 2


## So viele Sekunden ohne Treffer, bis der Schild wieder lädt.
func recharge_delay() -> float:
	return 5.0 - enchant_level
