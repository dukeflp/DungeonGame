class_name SpellData
extends Resource
## Ein Zauber, den der Zaubermeister beibringt. Die Listen haben einen Eintrag
## pro Stufe (Stufe 1, 2, 3).

enum Kind { FEUERBALL, FROSTWELLE, HEILUNG }

const MAX_LEVEL := 3

@export var id: StringName
@export var kind: Kind = Kind.FEUERBALL
@export var display_name := "Zauber"
@export var description := ""
@export var icon: Texture2D
@export var color := Color.WHITE
## Welcher Zauber-Knopf (1 bis 3).
@export_range(1, 3) var slot := 1
## Kosten in Wissen: lernen, auf Stufe 2, auf Stufe 3.
@export var costs: Array[int] = [5, 8, 12]
## Wie der Wert in `power` heißt, z. B. „Schaden“ oder „Heilt“.
@export var power_name := "Schaden"
## Schaden oder geheilte Lebenspunkte (4 = ein Herz).
@export var power: Array[int] = [6, 9, 13]
## Wartezeit in Sekunden, bis man wieder zaubern kann.
@export var cooldowns: Array[float] = [4.0, 3.5, 3.0]
## Frostwelle: so viele Sekunden bleiben Monster eingefroren.
@export var freeze_times: Array[float] = []
