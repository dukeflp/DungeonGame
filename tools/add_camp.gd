extends SceneTree
## Hat die Testwiese einmalig nach links um das Lager erweitert (Phase 4).
## Gibt nur die neuen Kacheldaten aus, die Szene selbst wird nicht verändert.
##   Godot --headless --path . --script res://tools/add_camp.gd -- <Ausgabeordner>

const FLOOR := 1
const VILLAGE := 0
const TERRAIN_GRAS := 0
const TERRAIN_WEG := 1
## Reicht bis in die alte Karte hinein, sonst bleibt an der Naht eine Lücke.
const AREA := Rect2i(-18, 0, 21, 24)
const PATHS := [
	Rect2i(-4, 10, 8, 2),   # Anschluss an den Hauptweg
	Rect2i(-13, 8, 11, 7),  # Lagerplatz
]


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var level: Node = load("res://scenes/levels/test_field.tscn").instantiate()
	var ground: TileMapLayer = level.get_node("Boden")
	var objects: TileMapLayer = level.get_node("Entities/Objekte")
	if ground.get_used_rect().position.x < 0:
		print("Das Lager gibt es schon.")
		level.free()
		quit()
		return

	var grass: Array[Vector2i] = []
	for y in AREA.size.y:
		for x in range(AREA.position.x, AREA.end.x):
			grass.append(Vector2i(x, y))
	ground.set_cells_terrain_connect(grass, 0, TERRAIN_GRAS)
	var dirt: Array[Vector2i] = []
	for r: Rect2i in PATHS:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				dirt.append(Vector2i(x, y))
	ground.set_cells_terrain_connect(dirt, 0, TERRAIN_WEG)

	var stamps: Dictionary = load("res://tools/generate_test_field.gd").get_script_constant_map()["STAMPS"]
	for i in 5:
		_stamp(objects, stamps["baumgruppe_b" if i % 2 == 0 else "baumgruppe_a"], Vector2i(-20 + i * 4, 0))
		_stamp(objects, stamps["baumgruppe_a" if i % 2 == 0 else "baumgruppe_b"], Vector2i(-20 + i * 4, 21))
	for y in range(3, 21, 2):
		_stamp(objects, stamps["baum_a" if y % 4 == 1 else "baum_b"], Vector2i(-18, y))
	for spot: Array in [
		["baum_a", -14, 4], ["baum_b", -15, 17], ["baum_a", -5, 17],
		["busch_gross", -11, 18], ["busch", -15, 13], ["busch2", -16, 4], ["busch", -9, 4],
		["stein", -15, 9], ["stumpf", -7, 17], ["laub", -3, 4], ["laub2", -3, 19], ["kiesel", -13, 16],
	]:
		_stamp(objects, stamps[spot[0]], Vector2i(spot[1], spot[2]))

	for pair: Array in [["boden", ground], ["objekte", objects]]:
		var file := FileAccess.open("%s/%s.b64" % [out, pair[0]], FileAccess.WRITE)
		file.store_string(Marshalls.raw_to_base64((pair[1] as TileMapLayer).tile_map_data))
		file.close()
	print("ok ", ground.get_used_rect())
	level.free()
	quit()


func _stamp(layer: TileMapLayer, s: Dictionary, at: Vector2i) -> void:
	var size: Vector2i = s["size"]
	for dy in size.y:
		for dx in size.x:
			var d := Vector2i(dx, dy)
			if not d in s["skip"]:
				layer.set_cell(at + d, VILLAGE, s["from"] + d)
