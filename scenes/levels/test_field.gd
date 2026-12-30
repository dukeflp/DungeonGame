extends Level
## Die Oberwelt: links das Lager, in der Mitte die Wiese, und rechts schließen ohne
## Ladepause die weiteren Gebiete an (gebiet.gd, zurzeit das verlassene Dorf).
## Läuft die Figur hinüber, wechseln Name, Musik, Licht und Stimmung.
##
## Die Wiese kann im Godot-Editor bemalt werden:
## - "Boden": Gras und Wege. Am besten mit dem Terrain-Pinsel malen
##   (unten im TileMap-Fenster: Reiter "Terrains" → "Gras" oder "Weg"),
##   dann setzt Godot die Übergänge automatisch.
## - "Entities/Objekte": Bäume, Büsche, Steine, Baumstümpfe.
##   Bäume und Stümpfe sind fest, Büsche und Steine nur Deko.
## Monster (scenes/monsters) und Truhen (scenes/props/chest.tscn) einfach
## unter "Entities" in die Szene ziehen. Der Monsterzähler zählt sie selbst.

## Links davon beginnt das Lager. Zurück zur Wiesenmusik geht es erst ein Stück
## weiter rechts, damit die Musik an der Grenze nicht hin und her springt.
const CAMP_EDGE := -8.0
const CAMP_LEAVE := 40.0
## So weit hinter der Grenze gilt ein neues Gebiet als betreten.
const ENTER_DEPTH := 48.0
const LEAVE_DEPTH := -8.0
## Auf diesem Stück hinter der Grenze gibt die Kamera den Blick nach oben und unten frei.
const CAMERA_BLEND := 90.0
## Auf diesem Stück wird es dunkel.
const DUSK_START := 40.0
const DUSK_LENGTH := 190.0
const DISCOVER_SOUND := preload("res://assets/sounds/entdeckt.wav")

## Das Gebiet, in dem die Figur gerade ist. null = Wiese.
var region: Gebiet = null

var _regions: Array[Gebiet] = []
var _darkness: Darkness
## Die Wiese selbst, ohne die Gebiete dahinter.
var _meadow := Rect2()

@onready var _ground: TileMapLayer = $Boden


func _ready() -> void:
	for child in _entities.get_children():
		if child is Gebiet:
			_regions.append(child)
	_regions.sort_custom(func(a: Gebiet, b: Gebiet) -> bool: return a.area.position.x < b.area.position.x)
	var cells := _ground.get_used_rect()
	_meadow = Rect2(Vector2(cells.position) * TILE, Vector2(cells.size) * TILE)
	_add_border_walls()
	_darkness = Darkness.new()
	_darkness.name = "Daemmerung"
	add_child(_darkness)
	super()
	if GameState.has_flag("boss:Gluthoehle") and not _regions[0].is_discovered():
		get_tree().create_timer(3.0, false).timeout.connect(_point_east)


## Beide Höhlen sind geschafft, aber im Osten war noch niemand.
func _point_east() -> void:
	if is_inside_tree() and region == null:
		_hud.point_to_map("Im Osten geht es weiter! Schau auf deine Karte.")


func _on_placed() -> void:
	region = _region_for(_player.position, 0.0)
	_update_view()


func _process(delta: float) -> void:
	super(delta)
	_update_view()
	if not _player.is_alive():
		return
	var now := _region_for(_player.position, ENTER_DEPTH)
	if now != region:
		_enter_region(now)
	Music.play(area_music(), 2.0)


# --- Gebiete -------------------------------------------------------------------

## In welchem Gebiet liegt der Punkt? So weit (`depth`) muss er hinter der Grenze
## sein. Wer schon drin ist, muss ein Stück zurück über die Grenze.
func _region_for(point: Vector2, depth: float) -> Gebiet:
	var found: Gebiet = null
	for next in _regions:
		if point.x > next.area.position.x + (LEAVE_DEPTH if next == region else depth):
			found = next
	return found


func _enter_region(now: Gebiet) -> void:
	region = now
	_hud.show_banner(place_name(), place_subtitle())
	show_tally(region.id if region != null else &"")
	set_air(region.ambience if region != null else ambience, 2.5)
	if region != null and not region.is_discovered():
		GameState.set_flag(region.flag())
		play_sound(DISCOVER_SOUND, -4.0)
		_hud.announce_map()


func place_name() -> String:
	return region.title if region != null else title


func place_subtitle() -> String:
	return region.subtitle if region != null else subtitle


func area_music() -> StringName:
	if region != null:
		return region.music
	var edge := CAMP_LEAVE if Music.current == &"lager" else CAMP_EDGE
	return &"lager" if _player.position.x < edge else music


func monster_group(monster: Monster) -> StringName:
	var home := monster.get_parent() as Gebiet
	return home.id if home != null else &""


func show_tally(group: StringName) -> void:
	super(region.id if region != null and group == &"" else group)


func set_air(kind: Ambience.Kind, seconds := 0.0) -> void:
	# Wer im Dorf lädt, startet gleich mit dessen Stimmung.
	super(region.ambience if region != null and seconds == 0.0 else kind, seconds)


func route(from: Vector2, to: Vector2, flying: bool) -> Vector2:
	for part in _regions:
		if part.paths != null and part.area.has_point(from):
			return part.paths.route(from, to, flying)
	return to


func is_free(at: Vector2, flying := false) -> bool:
	for part in _regions:
		if part.paths != null and part.area.has_point(at):
			return part.paths.is_free(Wegsuche.cell_at(at), flying)
	return super(at, flying)


func set_blocked(at: Vector2, blocked: bool) -> void:
	for part in _regions:
		if part.paths != null and part.area.has_point(at):
			part.paths.set_solid(Wegsuche.cell_at(at), blocked, blocked)


# --- Kamera, Licht und Kartenrand -------------------------------------------------

func _area() -> Rect2:
	return _meadow


func _limit_camera(_view: Rect2) -> void:
	_update_view()


## Kamera und Licht gehen hinter der Grenze gleitend ins neue Gebiet über.
func _update_view() -> void:
	var view := _area()
	var left := view.position.x
	var right := view.end.x
	var dusk := Color(0, 0, 0, 0)
	for part in _regions:
		var depth := _player.position.x - part.area.position.x
		var t := smoothstep(0.0, CAMERA_BLEND, depth)
		view.position.y = lerpf(view.position.y, part.area.position.y, t)
		view.end.y = lerpf(view.end.y, part.area.end.y, t)
		right = part.area.end.x
		var shade := smoothstep(DUSK_START, DUSK_START + DUSK_LENGTH, depth)
		dusk = Color(part.dusk, part.dusk.a * shade) if dusk.a == 0.0 else dusk.lerp(part.dusk, shade)
	super._limit_camera(Rect2(left, view.position.y, right - left, view.size.y))
	_darkness.set_dark(dusk)


## Unsichtbare Wände rund um die Karte, damit man nicht hinausläuft. Zwischen zwei
## Gebieten bleibt nur das Stück beim Weg offen.
func _add_border_walls() -> void:
	var body := StaticBody2D.new()
	body.name = "Kartenrand"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var areas: Array[Rect2] = [_area()]
	for part in _regions:
		areas.append(part.area)
	var top := INF
	var bottom := -INF
	for area in areas:
		top = minf(top, area.position.y)
		bottom = maxf(bottom, area.end.y)
		_add_wall(body, Rect2(area.position.x - TILE, area.position.y - TILE, area.size.x + 2.0 * TILE, TILE))
		_add_wall(body, Rect2(area.position.x - TILE, area.end.y, area.size.x + 2.0 * TILE, TILE))
	_add_wall(body, Rect2(areas[0].position.x - TILE, top, TILE, bottom - top))
	_add_wall(body, Rect2(areas[-1].end.x, top, TILE, bottom - top))
	for part in _regions:
		_add_wall(body, Rect2(part.area.position.x - 4.0, top, 8.0, part.gate.x - top))
		_add_wall(body, Rect2(part.area.position.x - 4.0, part.gate.y, 8.0, bottom - part.gate.y))


func _add_wall(body: StaticBody2D, wall: Rect2) -> void:
	var rect := RectangleShape2D.new()
	rect.size = wall.size
	var shape := CollisionShape2D.new()
	shape.shape = rect
	shape.position = wall.get_center()
	body.add_child(shape)
