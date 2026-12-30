class_name Gebiet
extends Node2D
## Ein Abschnitt der Oberwelt, der ohne Ladepause an den vorigen anschließt. Er
## liegt fertig in der Szene der Wiese und bringt alles mit: Boden, Wald, Monster,
## Kisten, dazu Name, Musik und Stimmung. Den Wechsel selbst regelt test_field.gd.
##
## Das Dorf baut tools/make_dorf.py.

## Kurzname für Spielstand und Karte, z. B. „dorf“.
@export var id := &""
@export var title := ""
@export var subtitle := ""
@export var music := &""
@export var ambience := Ambience.Kind.NONE
## Lage in der Welt (Pixel).
@export var area := Rect2()
## So dämmrig ist es dort. Die Deckkraft sagt, wie stark.
@export var dusk := Color(0, 0, 0, 0)
## Am linken Rand ist die Grenze nur hier offen (von y bis y).
@export var gate := Vector2(144, 208)

const WALKERS := 1 | Monster.LOW_LAYER
const FLYERS := 1

var paths: Wegsuche = null


func flag() -> String:
	return "gebiet:" + id


func is_discovered() -> bool:
	return GameState.has_flag(flag())


## Sucht alle festen Dinge zusammen. Erst beim ersten Physik-Schritt, vorher
## wissen die Bäume und Häuser noch nicht, wo sie stehen.
func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	var cells := Rect2i(area.position / Wegsuche.TILE, area.size / Wegsuche.TILE)
	var grid := Wegsuche.new(cells)
	var query := PhysicsShapeQueryParameters2D.new()
	var body := RectangleShape2D.new()
	body.size = Vector2(13, 9)
	query.shape = body
	var space := get_world_2d().direct_space_state
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			query.transform = Transform2D(0.0, (Vector2(x, y) + Vector2(0.5, 0.5)) * Wegsuche.TILE)
			query.collision_mask = WALKERS
			if space.intersect_shape(query, 1).is_empty():
				continue
			query.collision_mask = FLYERS
			grid.set_solid(Vector2i(x, y), true, not space.intersect_shape(query, 1).is_empty())
	paths = grid
