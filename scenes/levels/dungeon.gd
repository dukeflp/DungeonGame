class_name Dungeon
extends Level
## Eine Höhle. Der Aufbau steht als Textkarte in der Szene („Map“ im Inspektor),
## ein Zeichen pro Feld. So lassen sich später auch Zufalls-Höhlen bauen.
##
##   #  Fels           .  Boden          ~  Wasser oder Lava
##   E  Ausgang (drei nebeneinander, ganz unten im Schacht)
##   F  Lagerfeuer     k  Leuchtkristall  o  Krug
##   ^  Stachelfalle   D  Tor mit Schloss G  Gitter eines Kampfraums
##   X  brüchige Wand  A  markiert einen Kampfraum
##   1 bis 9  Kisten (Inhalt unter „Chests“), B  Endgegner
##   R  Kiste nach dem Endgegner         T  magischer Kreis nach draußen
##   b Fledermaus  s Spinne  u Totenkopf  i Irrlicht  z Zyklop
##   f Flämmchen   g Glutspinne
##   w Waschbär    m Maulwurf  p Giftpilz   h Schlange
##   P  Pulverfass     K  goldener Waschbär mit dem Schlüssel

const MONSTERS := {
	"b": ["Fledermaus", preload("res://scenes/monsters/bat.tscn")],
	"s": ["Spinne", preload("res://scenes/monsters/spinne.tscn")],
	"u": ["Totenkopf", preload("res://scenes/monsters/totenkopf.tscn")],
	"i": ["Irrlicht", preload("res://scenes/monsters/irrlicht.tscn")],
	"z": ["Zyklop", preload("res://scenes/monsters/zyklop.tscn")],
	"f": ["Flaemmchen", preload("res://scenes/monsters/flaemmchen.tscn")],
	"g": ["Glutspinne", preload("res://scenes/monsters/glutspinne.tscn")],
	"w": ["Waschbaer", preload("res://scenes/monsters/waschbaer.tscn")],
	"m": ["Maulwurf", preload("res://scenes/monsters/maulwurf.tscn")],
	"p": ["Giftpilz", preload("res://scenes/monsters/giftpilz.tscn")],
	"h": ["Schlange", preload("res://scenes/monsters/schlange.tscn")],
}
const CHEST := preload("res://scenes/props/chest.tscn")
const BIG_CHEST := preload("res://assets/props/chest_big.png")
const CAMPFIRE := preload("res://scenes/props/campfire.tscn")
const CRYSTAL := preload("res://scenes/props/crystal.tscn")
const POT := preload("res://scenes/props/pot.tscn")
const SPIKES := preload("res://scenes/props/spike_trap.tscn")
const DOOR := preload("res://scenes/props/locked_door.tscn")
const GATE := preload("res://scenes/props/gate.tscn")
const KEG := preload("res://scenes/props/pulverfass.tscn")
const GOLDEN := preload("res://scenes/monsters/goldwaschbaer.tscn")
const CRACKED := preload("res://scenes/props/cracked_wall.tscn")
const EXIT := preload("res://scenes/props/cave_exit.tscn")
const TELEPORTER := preload("res://scenes/props/teleporter.tscn")
const GATE_SOUND := preload("res://assets/sounds/aufprall.wav")

## Nachbarfelder in der Reihenfolge der Kachelbilder (siehe tools/make_phase5_assets.py).
const AROUND: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]

enum Ground { TOP, FACE, FLOOR, PIT }

@export_multiline var map := ""
@export var tiles: Texture2D
## Inhalt der Kisten: "1" bis "9" und "R" → {item, coins, key, heart, big}
@export var chests := {}
@export var boss_scene: PackedScene
@export var crystal_texture: Texture2D
@export var crystal_color := Color("7fd0ff")
## Lava leuchtet, Wasser nicht.
@export var pit_glows := false
@export var dark := Color(0.03, 0.03, 0.09, 0.8)
## Zu diesem Eingang auf der Wiese führt der Ausgang.
@export var exit_spawn := ""


## Ein Kampfraum: Die Gitter schließen sich, bis alle Monster darin besiegt sind.
class Arena:
	var flag := ""
	var cells := {}
	var gates: Array[Node] = []
	var monsters: Array[Node] = []
	var boss: Boss = null
	var running := false
	var done := false


var _rows: PackedStringArray
var _size := Vector2i.ZERO
var _arenas: Array[Arena] = []
## Monster und ihr Startfeld
var _homes := {}
var _paths: Wegsuche
var _counts := {}
var _boss_flag := ""


func _ready() -> void:
	_rows = map.strip_edges(false, true).split("\n", false)
	for row in _rows:
		_size.x = maxi(_size.x, row.length())
	_size.y = _rows.size()
	_boss_flag = "boss:" + name
	_build_ground()
	_build_grids()
	_build_things()
	_build_arenas()
	var darkness := Darkness.new()
	darkness.name = "Dunkelheit"
	darkness.dark = dark
	add_child(darkness)
	if pit_glows:
		darkness.fixed_lights = _lava_lights()
	super()


func _area() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(_size) * TILE)


# --- Karte lesen ---------------------------------------------------------------

func _char(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= _rows.size() or cell.x < 0 or cell.x >= _rows[cell.y].length():
		return "#"
	return _rows[cell.y][cell.x]


func _is_rock(cell: Vector2i) -> bool:
	return _char(cell) in ["#", " "]


func is_rock(at: Vector2) -> bool:
	return _is_rock(cell_at(at))


func _ground_at(cell: Vector2i) -> Ground:
	if _is_rock(cell):
		# Fels direkt über dem Boden sieht man von vorn.
		return Ground.TOP if _is_rock(cell + Vector2i.DOWN) else Ground.FACE
	return Ground.PIT if _char(cell) == "~" else Ground.FLOOR


func cell_at(point: Vector2) -> Vector2i:
	return Wegsuche.cell_at(point)


## Mitte unten im Feld: dort stehen Figuren und Gegenstände.
func _foot(cell: Vector2i) -> Vector2:
	return Vector2(cell) * TILE + Vector2(TILE / 2.0, TILE)


# --- Boden und Wände -------------------------------------------------------------

func _build_ground() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(1, Monster.LOW_LAYER)
	tile_set.set_physics_layer_collision_mask(1, 0)
	var source := TileSetAtlasSource.new()
	source.texture = tiles
	source.texture_region_size = Vector2i(16, 16)
	tile_set.add_source(source, 0)

	var ground := TileMapLayer.new()
	ground.name = "Boden"
	ground.z_index = -4
	ground.tile_set = tile_set
	var pit := TileMapLayer.new()
	pit.name = "Abgrund"
	pit.z_index = -4
	pit.tile_set = tile_set
	var flow := ShaderMaterial.new()
	flow.shader = preload("res://assets/shaders/flow.gdshader")
	pit.material = flow

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)  # gleiche Höhle, gleiches Aussehen
	for y in _size.y:
		for x in _size.x:
			var cell := Vector2i(x, y)
			match _ground_at(cell):
				Ground.TOP:
					var mask := _mask(cell, Ground.TOP)
					_put(ground, source, cell, Vector2i(mask % 16, mask / 16), 0 if mask != 0 else -1)
				Ground.FACE:
					_put(ground, source, cell, _face_tile(cell, rng.randi_range(0, 3)), 0)
				Ground.PIT:
					var mask := _mask(cell, Ground.PIT)
					_put(pit, source, cell, Vector2i(mask % 16, 18 + mask / 16), 1)
				Ground.FLOOR:
					var variant := rng.randi_range(0, 7) if rng.randf() < 0.22 else [0, 1, 4][rng.randi_range(0, 2)] as int
					_put(ground, source, cell, Vector2i(variant, 16), -1)
	add_child(ground)
	move_child(ground, 0)
	add_child(pit)
	move_child(pit, 1)


func _put(layer: TileMapLayer, source: TileSetAtlasSource, cell: Vector2i, tile: Vector2i, solid_layer: int) -> void:
	if not source.has_tile(tile):
		source.create_tile(tile)
		if solid_layer >= 0:
			var data := source.get_tile_data(tile, 0)
			data.add_collision_polygon(solid_layer)
			data.set_collision_polygon_points(solid_layer, 0, PackedVector2Array([
				Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8),
			]))
	layer.set_cell(cell, 0, tile)


## Welche der acht Nachbarn sind etwas anderes? Daraus ergibt sich das Kantenbild.
func _mask(cell: Vector2i, ground: Ground) -> int:
	var mask := 0
	for i in AROUND.size():
		if _ground_at(cell + AROUND[i]) != ground:
			mask |= 1 << i
	return mask


func _face_tile(cell: Vector2i, variant: int) -> Vector2i:
	var open_left := 0 if _is_rock(cell + Vector2i.LEFT) else 1
	var open_right := 0 if _is_rock(cell + Vector2i.RIGHT) else 2
	return Vector2i(variant * 4 + open_left + open_right, 17)


## Für jeden Lava-See ein paar Lichter, gut verteilt.
func _lava_lights() -> Array[Vector3]:
	var lights: Array[Vector3] = []
	for y in _size.y:
		for x in _size.x:
			if _char(Vector2i(x, y)) != "~":
				continue
			var at := Vector2(x + 0.5, y + 0.5) * TILE
			var near := false
			for light in lights:
				if at.distance_to(Vector2(light.x, light.y)) < 52.0:
					near = true
					break
			if not near:
				lights.append(Vector3(at.x, at.y, 66.0))
	return lights


# --- Wegsuche --------------------------------------------------------------------

func _build_grids() -> void:
	_paths = Wegsuche.new(Rect2i(Vector2i.ZERO, _size))
	for y in _size.y:
		for x in _size.x:
			var cell := Vector2i(x, y)
			var kind := _char(cell)
			var wall := _is_rock(cell) or kind in ["D", "X"]
			_paths.set_solid(cell, wall or kind in ["~", "k", "o", "F", "P"] or kind.is_valid_int(), wall)


func set_blocked(at: Vector2, blocked: bool) -> void:
	_paths.set_solid(cell_at(at), blocked, blocked)


func route(from: Vector2, to: Vector2, flying: bool) -> Vector2:
	return _paths.route(from, to, flying)


func is_free(at: Vector2, flying := false) -> bool:
	return _paths.is_free(cell_at(at), flying)


# --- Einrichtung -------------------------------------------------------------------

func _build_things() -> void:
	var entrances := []
	for y in _size.y:
		for x in _size.x:
			var cell := Vector2i(x, y)
			var kind := _char(cell)
			if MONSTERS.has(kind):
				var monster := _add(MONSTERS[kind][1], MONSTERS[kind][0], cell, Vector2(0, -3))
				_homes[monster] = cell
			elif chests.has(kind) and kind.is_valid_int():
				_add_chest(kind, cell)
			else:
				match kind:
					"F":
						_add(CAMPFIRE, "Lagerfeuer", cell)
					"k":
						var crystal := _add(CRYSTAL, "Kristall", cell, Vector2(0, -3), false)
						crystal.set(&"texture", crystal_texture)
						crystal.set(&"color", crystal_color)
						_entities.add_child(crystal)
					"o":
						_add(POT, "Krug", cell, Vector2(0, -2))
					"P":
						_add(KEG, "Pulverfass", cell, Vector2(0, -2))
					"K":
						if not GameState.has_flag("schluessel:" + name):
							_homes[_add(GOLDEN, "Goldwaschbaer", cell, Vector2(0, -3))] = cell
					"^":
						var spikes := _add(SPIKES, "Stacheln", cell, Vector2.ZERO, false)
						spikes.set(&"phase", fmod((x + y) * 0.5, 1.0))
						_entities.add_child(spikes)
					"X":
						_add_cracked_wall(cell)
					"D":
						_add_door(cell)
					"B":
						if not GameState.has_flag(_boss_flag):
							_homes[_add(boss_scene, "Endgegner", cell)] = cell
					"R", "T":
						if GameState.has_flag(_boss_flag):
							_add_reward(kind, cell)
					"E":
						entrances.append(cell)
	if not entrances.is_empty():
		var exit := EXIT.instantiate()
		exit.name = "Ausgang"
		exit.position = _foot(entrances[entrances.size() / 2])
		exit.set(&"target_spawn", exit_spawn)
		_entities.add_child(exit)
		_player.position = exit.call(&"spawn_position")
		_player.facing = Vector2.UP


## Stellt etwas auf ein Feld. Gleiche Dinge bekommen eine Nummer, damit ihre
## Namen im Spielstand eindeutig bleiben.
func _add(scene: PackedScene, thing: String, cell: Vector2i, offset := Vector2.ZERO, insert := true) -> Node2D:
	var node: Node2D = scene.instantiate()
	_counts[thing] = int(_counts.get(thing, 0)) + 1
	node.name = "%s%d" % [thing, _counts[thing]]
	node.position = _foot(cell) + offset
	if insert:
		_entities.add_child(node)
	return node


func _add_chest(kind: String, cell: Vector2i) -> Node2D:
	var info: Dictionary = chests[kind]
	var chest: Node2D = CHEST.instantiate()
	chest.name = "Kiste" + kind
	chest.position = _foot(cell) + Vector2(0, -3)
	chest.set(&"content", info.get("item"))
	chest.set(&"coins", info.get("coins", 0))
	chest.set(&"wissen", info.get("wissen", 0))
	chest.set(&"has_key", info.get("key", false))
	chest.set(&"has_heart", info.get("heart", false))
	if info.get("big", false):
		chest.set(&"chest_texture", BIG_CHEST)
		chest.set(&"light_radius", 52.0)
	_entities.add_child(chest)
	return chest


func _add_cracked_wall(cell: Vector2i) -> void:
	var flag := "wand:%s:%d:%d" % [name, cell.x, cell.y]
	if GameState.has_flag(flag):
		_paths.set_solid(cell, false, false)
		return
	var wall := _add(CRACKED, "Wand", cell)
	wall.set(&"flag", flag)
	wall.call(&"setup", tiles, Rect2(Vector2(_face_tile(cell, 1)) * TILE, Vector2(TILE, TILE)))


## Nebeneinanderliegende Schlossblöcke bilden ein Tor.
func _add_door(cell: Vector2i) -> void:
	if _char(cell + Vector2i.LEFT) == "D" or _char(cell + Vector2i.UP) == "D":
		return  # gehört schon zum Tor daneben
	var flag := "tor:%s:%d:%d" % [name, cell.x, cell.y]
	var group: Array[Node] = []
	for at: Vector2i in _flood(cell, func(c: Vector2i) -> bool: return _char(c) == "D"):
		if GameState.has_flag(flag):
			_paths.set_solid(at, false, false)
		else:
			group.append(_add(DOOR, "Tor", at))
	for block in group:
		block.set(&"flag", flag)
		block.set(&"group", group)


func _add_reward(kind: String, cell: Vector2i) -> Node2D:
	if kind == "R":
		_paths.set_solid(cell, true, false)
		return _add_chest("R", cell)
	var circle := _add(TELEPORTER, "Kreis", cell, Vector2(0, -8), false)
	circle.set(&"target_spawn", exit_spawn)
	_entities.add_child(circle)
	return circle


func _flood(start: Vector2i, allowed: Callable) -> Dictionary:
	var found := {start: true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for side in Wegsuche.SIDES:
			var next := cell + side
			if not found.has(next) and allowed.call(next):
				found[next] = true
				open.append(next)
	return found


# --- Kampfräume ----------------------------------------------------------------------

func _build_arenas() -> void:
	var gates := {}
	for y in _size.y:
		for x in _size.x:
			if _char(Vector2i(x, y)) == "G":
				gates[Vector2i(x, y)] = _add(GATE, "Gitter", Vector2i(x, y))
	for y in _size.y:
		for x in _size.x:
			var kind := _char(Vector2i(x, y))
			if kind != "A" and kind != "B":
				continue
			var arena := Arena.new()
			arena.flag = _boss_flag if kind == "B" else "raum:%s:%d:%d" % [name, x, y]
			arena.done = GameState.has_flag(arena.flag)
			arena.cells = _flood(Vector2i(x, y), func(c: Vector2i) -> bool:
				return not _is_rock(c) and not _char(c) in ["G", "D", "X"])
			for gate: Vector2i in gates:
				for side in Wegsuche.SIDES:
					if arena.cells.has(gate + side):
						arena.gates.append(gates[gate])
						break
			for monster: Monster in _homes:
				if arena.cells.has(_homes[monster]):
					arena.monsters.append(monster)
					if monster is Boss:
						arena.boss = monster
						(monster as Boss).arena = _bounds(arena.cells)
			_arenas.append(arena)


func _bounds(cells: Dictionary) -> Rect2:
	var box := Rect2i(cells.keys()[0], Vector2i.ONE)
	for cell: Vector2i in cells:
		box = box.merge(Rect2i(cell, Vector2i.ONE))
	return Rect2(Vector2(box.position) * TILE, Vector2(box.size) * TILE)


func _physics_process(_delta: float) -> void:
	for arena in _arenas:
		if arena.done or not _player.is_alive():
			continue
		arena.monsters = arena.monsters.filter(func(m: Variant) -> bool: return is_instance_valid(m))
		if arena.running:
			if arena.monsters.is_empty():
				_finish_arena(arena)
			else:
				_keep_inside(arena)
		elif arena.monsters.is_empty():
			arena.done = true  # alle schon vorher herausgelockt und besiegt
			GameState.set_flag(arena.flag)
		elif arena.cells.has(cell_at(_player.position)) and _away_from(arena.gates):
			_start_arena(arena)


## Ein Monster, das der Figur vorher nach draußen gefolgt ist, stünde jetzt hinter
## dem Gitter. Dann ginge es nie wieder auf. Deshalb kommt es zurück an seinen Platz.
func _keep_inside(arena: Arena) -> void:
	for monster: Monster in arena.monsters:
		if not monster is Boss and not arena.cells.has(cell_at(monster.position)):
			monster.position = _foot(_homes[monster]) + Vector2(0, -3)


func _away_from(gates: Array[Node]) -> bool:
	for gate: Node2D in gates:
		if (gate.position + Vector2(0, -8)).distance_to(_player.position) < 20.0:
			return false
	return true


func _start_arena(arena: Arena) -> void:
	arena.running = true
	for gate in arena.gates:
		gate.call(&"set_closed", true)
	play_sound(GATE_SOUND)
	for monster in arena.monsters:
		monster.call(&"alert")
	Music.play(&"endgegner" if arena.boss != null else &"kampf", 0.4)
	if arena.boss != null:
		_hud.show_boss(arena.boss)
		_hud.show_banner(arena.boss.display_name, arena.boss.subtitle)
	else:
		_hud.show_toast("Das Gitter ist zu! Besiege alle Monster.", Color("ffb066"))


func _finish_arena(arena: Arena) -> void:
	arena.running = false
	arena.done = true
	GameState.set_flag(arena.flag)
	for gate in arena.gates:
		gate.call(&"set_closed", false)
	play_sound(GATE_SOUND)
	if arena.flag != _boss_flag:
		_hud.show_toast("Geschafft! Das Gitter ist offen.", GOLD)
		Music.play(area_music(), 2.0)
		return
	# Erst die Siegesfanfare, dann wieder die Höhlenmusik.
	get_tree().create_timer(4.0, false).timeout.connect(func() -> void:
		if _player.is_alive() and Music.current == &"":
			Music.play(area_music(), 3.0))
	_hud.show_banner("Sieg!", "Schau, was er bewacht hat.")
	for y in _size.y:
		for x in _size.x:
			if _char(Vector2i(x, y)) in ["R", "T"]:
				var reward := _add_reward(_char(Vector2i(x, y)), Vector2i(x, y))
				if reward.position.distance_to(_player.position) < 14.0 and _char(Vector2i(x, y)) == "R":
					_player.position = reward.position + Vector2(0, 14)  # nicht in der Kiste stecken bleiben
				OneShotFx.spawn(_entities, reward.position + Vector2(0, -6), preload("res://assets/fx/spark.png"), 9, 0.7)
