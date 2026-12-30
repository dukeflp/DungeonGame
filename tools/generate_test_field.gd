extends SceneTree
## Baut die erste Version der Testwiese (scenes/levels/test_field.tscn).
##
## ACHTUNG: Überschreibt die Szene! Nur einmal zum Start benutzt –
## danach wird die Karte im Godot-Editor weiterbemalt. Monster und Truhen
## wurden später von Hand in die Szene eingesetzt; dieses Skript kennt sie nicht.
##   Godot --headless --path . --script res://tools/generate_test_field.gd

const OUT := "res://scenes/levels/test_field.tscn"
const SIZE := Vector2i(40, 24)
const FLOOR := 1    # Quelle "floor.png" im Tileset (Gras/Weg mit Autotiling)
const VILLAGE := 0  # Quelle "village_abandoned.png" (Bäume, Büsche, Steine …)
const TERRAIN_GRAS := 0
const TERRAIN_WEG := 1

## Mehrteilige Objekte: Liste von Kacheln im Atlas, relativ zur linken oberen Ecke.
const STAMPS := {
	"baumgruppe_a": {"from": Vector2i(0, 6), "size": Vector2i(4, 3), "skip": [Vector2i(0, 0), Vector2i(3, 0)]},
	"baumgruppe_b": {"from": Vector2i(0, 9), "size": Vector2i(4, 3), "skip": [Vector2i(0, 0), Vector2i(3, 0)]},
	"baum_a": {"from": Vector2i(4, 6), "size": Vector2i(2, 2), "skip": []},
	"baum_b": {"from": Vector2i(4, 9), "size": Vector2i(2, 2), "skip": []},
	"busch_gross": {"from": Vector2i(7, 5), "size": Vector2i(2, 2), "skip": []},
	"busch": {"from": Vector2i(4, 5), "size": Vector2i(1, 1), "skip": []},
	"busch2": {"from": Vector2i(5, 5), "size": Vector2i(1, 1), "skip": []},
	"stumpf": {"from": Vector2i(7, 7), "size": Vector2i(1, 1), "skip": []},
	"stein": {"from": Vector2i(7, 3), "size": Vector2i(1, 1), "skip": []},
	"stein_gross": {"from": Vector2i(8, 3), "size": Vector2i(2, 1), "skip": []},
	"kiesel": {"from": Vector2i(9, 4), "size": Vector2i(1, 1), "skip": []},
	"laub": {"from": Vector2i(4, 8), "size": Vector2i(1, 1), "skip": []},
	"laub2": {"from": Vector2i(5, 8), "size": Vector2i(1, 1), "skip": []},
}

## Wege: Rechtecke (x, y, Breite, Höhe) in Kacheln.
const PATHS := [
	Rect2i(0, 10, 40, 2),   # Hauptweg von links nach rechts
	Rect2i(18, 3, 2, 7),    # Abzweig nach oben
	Rect2i(28, 12, 2, 3),   # Abzweig nach unten …
	Rect2i(26, 15, 6, 4),   # … zum kleinen Platz
]


func _initialize() -> void:
	var tileset: TileSet = load("res://assets/tilesets/field_tileset.tres")
	var root := Node2D.new()
	root.name = "TestField"
	root.set_script(load("res://scenes/levels/test_field.gd"))

	var ground := TileMapLayer.new()
	ground.name = "Boden"
	ground.tile_set = tileset
	_add(root, ground, root)
	var grass: Array[Vector2i] = []
	for y in SIZE.y:
		for x in SIZE.x:
			grass.append(Vector2i(x, y))
	ground.set_cells_terrain_connect(grass, 0, TERRAIN_GRAS)
	var dirt: Array[Vector2i] = []
	for r: Rect2i in PATHS:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				dirt.append(Vector2i(x, y))
	ground.set_cells_terrain_connect(dirt, 0, TERRAIN_WEG)

	var entities := Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	_add(root, entities, root)

	var objects := TileMapLayer.new()
	objects.name = "Objekte"
	objects.tile_set = tileset
	objects.y_sort_enabled = true
	_add(entities, objects, root)
	_place_objects(objects)

	var player: Node2D = load("res://scenes/player/player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.position = _feet(Vector2i(5, 11))
	_add(entities, player, root)

	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(root, hud, root)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("%s -> %s" % [OUT, error_string(err)])
	root.free()
	quit()


func _place_objects(layer: TileMapLayer) -> void:
	# Waldrand oben und unten
	for i in 10:
		_stamp(layer, "baumgruppe_a" if i % 2 == 0 else "baumgruppe_b", Vector2i(i * 4, 0))
		_stamp(layer, "baumgruppe_b" if i % 2 == 0 else "baumgruppe_a", Vector2i(i * 4, 21))
	# Bäume links und rechts (Lücke für den Weg)
	for y in [3, 5, 7, 13, 15, 17, 19]:
		_stamp(layer, "baum_a" if y % 4 == 1 else "baum_b", Vector2i(0, y))
		_stamp(layer, "baum_b" if y % 4 == 1 else "baum_a", Vector2i(38, y))
	# Innen verteilt
	for spot: Array in [
		["baum_a", 8, 4], ["baum_b", 12, 14], ["baum_a", 22, 16], ["baum_b", 33, 5],
		["baumgruppe_a", 24, 3], ["baumgruppe_b", 5, 15],
		["stumpf", 14, 7], ["stumpf", 34, 14],
		["busch_gross", 10, 17], ["busch_gross", 30, 7],
		["busch", 4, 6], ["busch2", 15, 3], ["busch", 23, 8], ["busch2", 36, 8],
		["busch", 20, 14], ["busch2", 3, 18], ["busch", 33, 19],
		["stein", 6, 8], ["stein", 24, 13], ["stein", 35, 17], ["stein_gross", 13, 18],
		["kiesel", 21, 6], ["kiesel", 16, 13], ["kiesel", 31, 13],
		["laub", 9, 9], ["laub2", 27, 8], ["laub2", 17, 16],
	]:
		_stamp(layer, spot[0], Vector2i(spot[1], spot[2]))


func _stamp(layer: TileMapLayer, stamp_name: String, at: Vector2i) -> void:
	var s: Dictionary = STAMPS[stamp_name]
	var size: Vector2i = s["size"]
	for dy in size.y:
		for dx in size.x:
			var d := Vector2i(dx, dy)
			if d in s["skip"]:
				continue
			layer.set_cell(at + d, VILLAGE, s["from"] + d)


## Position der Füße in der Mitte einer Kachel (etwas unterhalb der Mitte).
func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * 16 + 8, cell.y * 16 + 12)


func _add(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node
