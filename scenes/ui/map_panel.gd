class_name MapPanel
extends Control
## Die Weltkarte. Zeigt alle entdeckten Gebiete, die Figur und das nächste Ziel.
## Ziehen verschiebt die Karte, Antippen erklärt einen Ort. Über allem, was noch
## unbekannt ist, hängen Wolken. Betritt man ein neues Gebiet, ziehen sie beim
## nächsten Öffnen davon.

signal closed

const MAP := preload("res://assets/ui/weltkarte.png")
const ICONS := preload("res://assets/ui/karten_symbole.png")
const CLOUD := preload("res://assets/ui/karten_wolke.png")
const OPEN_SOUND := preload("res://assets/sounds/karte.wav")
const REVEAL_SOUND := preload("res://assets/sounds/entdeckt.wav")
const HERO := preload("res://assets/characters/hero/idle.png")
const GOLD := Color("ffcf4a")
const DIM := Color("c9c0d8")
const DONE := Color("7be36b")
const ICON_SIZE := 16.0
## So nah muss man einen Ort antippen.
const TAP_RANGE := 15.0
const CLOUD_STEP := Vector2(24, 13)
## So viel Rand bleibt rund um ein bekanntes Gebiet frei.
const CLOUD_GAP := 11.0
const DEEP_CLOUD := Color(0.36, 0.36, 0.56)

## Für diese Gebiete sind die Wolken schon einmal weggezogen.
static var _revealed := {}

var _offset := Vector2.ZERO
var _time := 0.0
var _player_at := Vector2.ZERO
var _goal := {}
var _chosen := {}
var _drag := false
var _moved := 0.0
var _opening := {}
var _clouds: Array[Dictionary] = []

var _panel: PanelContainer
var _view: Control
var _goal_label: Label
var _name_label: Label
var _text_label: Label
var _sound := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_sound.bus = &"Effekte"
	_sound.volume_db = -8.0
	add_child(_sound)
	_build()
	_place_clouds()


func open(player: Player) -> void:
	visible = true
	var level := get_tree().get_first_node_in_group(&"level")
	_player_at = Weltkarte.player_spot(level.name, player.position)
	_goal = Weltkarte.goal()
	_goal_label.text = _goal["text"]
	_play(OPEN_SOUND)
	_opening = {}
	for entry: Dictionary in Weltkarte.REGIONS:
		var id: String = entry["id"]
		if entry["flag"] != "" and Weltkarte.is_known(entry) and not _revealed.has(id):
			# Frisch entdeckt: Die Wolken ziehen weg. Wer weiterspielt, kennt es schon.
			if GameState.map_news:
				_opening[id] = _time + 0.6
			_revealed[id] = true
	GameState.map_news = false
	_tint_clouds()
	if not _opening.is_empty():
		get_tree().create_timer(0.6, true).timeout.connect(_play.bind(REVEAL_SOUND))
	_choose({})
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.92, 0.92)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 0.12)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_center_on(_player_at)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _play(stream: AudioStream) -> void:
	_sound.stream = stream
	_sound.play()


func _notification(what: int) -> void:
	# Android-Zurück-Geste schließt die Karte.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"map")):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		_view.queue_redraw()


# --- Verschieben und Antippen -----------------------------------------------------

func _center_on(point: Vector2) -> void:
	_offset = point - _view.size / 2.0
	_clamp_offset()


func _clamp_offset() -> void:
	_offset = _offset.clamp(Vector2.ZERO, (MAP.get_size() - _view.size).max(Vector2.ZERO)).round()


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = event.is_pressed()
		if _drag:
			_moved = 0.0
		elif _moved < 5.0:
			_tap((event as InputEventMouseButton).position + _offset)
	elif event is InputEventMouseMotion and _drag:
		var step := (event as InputEventMouseMotion).relative
		_moved += step.length()
		_offset -= step
		_clamp_offset()


func _tap(point: Vector2) -> void:
	var best := {}
	var best_distance := TAP_RANGE
	for entry: Dictionary in Weltkarte.PLACES + Weltkarte.UNKNOWN:
		var distance := point.distance_to(Weltkarte.spot_of_tile(entry["at"]))
		if distance < best_distance and (not entry.has("region") or Weltkarte.is_known(entry)):
			best = entry
			best_distance = distance
	if best.is_empty():
		for entry: Dictionary in Weltkarte.REGIONS:
			var area: Rect2 = entry["area"]
			if Rect2(Weltkarte.spot_of_tile(area.position), area.size * Weltkarte.SCALE).has_point(point):
				best = entry if Weltkarte.is_known(entry) else {"text": "Unbekannt. Finde heraus, was dort ist!"}
	_play(preload("res://assets/sounds/ui_select.wav"))
	_choose(best)


## Unten steht, was es an diesem Ort gibt.
func _choose(entry: Dictionary) -> void:
	_chosen = entry
	if entry.is_empty():
		_name_label.text = "Karte"
		_text_label.text = "Ziehen: umschauen. Antippen: mehr erfahren."
		return
	_name_label.text = str(entry.get("title", "???"))
	var parts: Array[String] = []
	if entry.has("needs") and not GameState.has_flag(entry["needs"]):
		parts.append(str(entry["locked"]))
	else:
		if entry.has("text"):
			parts.append(str(entry["text"]))
		if entry.has("boss"):
			parts.append("%s %s" % [entry["boss"], "besiegt" if Weltkarte.boss_beaten(entry) else "wartet noch"])
		var count := Weltkarte.chests(entry)
		if count.y > 0:
			parts.append("Kisten %d von %d" % [count.x, count.y])
	_text_label.text = ", ".join(parts)


# --- Zeichnen -----------------------------------------------------------------------

func _draw_map() -> void:
	_view.draw_texture(MAP, -_offset)
	for entry: Dictionary in Weltkarte.REGIONS:
		if Weltkarte.is_known(entry):
			_text_at(Weltkarte.spot_of_tile(entry["label"]) - _offset, entry["title"], Color(1, 1, 1, 0.85))
	for entry: Dictionary in Weltkarte.PLACES:
		if Weltkarte.is_known(entry):
			_draw_place(entry)
	_draw_clouds()
	_draw_goal()
	for entry: Dictionary in Weltkarte.UNKNOWN:
		_text_at(Weltkarte.spot_of_tile(entry["at"]) - _offset + Vector2(0, roundf(sin(_time * 2.0))), "???", Color("8a86b8"), 18)
	_draw_player()


func _draw_place(entry: Dictionary) -> void:
	var at := (Weltkarte.spot_of_tile(entry["at"]) - _offset).round()
	if entry == _chosen:
		_view.draw_arc(at, 11.0 + sin(_time * 6.0), 0.0, TAU, 28, GOLD, 1.0)
	_draw_icon(entry["icon"], at)
	if not entry.has("boss"):
		return
	# Kopf des Endgegners: besiegt blass mit Haken, sonst in Farbe.
	var beaten := Weltkarte.boss_beaten(entry)
	_draw_icon(entry["face"], at + Vector2(13, -6), Color(1, 1, 1, 0.45) if beaten else Color.WHITE)
	if beaten:
		var tick := PackedVector2Array([at + Vector2(9, -6), at + Vector2(12, -2), at + Vector2(19, -11)])
		_view.draw_polyline(tick, Color("10210c"), 4.0)
		_view.draw_polyline(tick, DONE, 2.0)


func _draw_icon(icon: int, at: Vector2, tint := Color.WHITE) -> void:
	var half := Vector2(ICON_SIZE, ICON_SIZE) / 2.0
	_view.draw_texture_rect_region(ICONS, Rect2((at - half).round(), half * 2.0), Rect2(icon * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE), tint)


## Hüpfender gelber Pfeil über dem nächsten Ziel.
func _draw_goal() -> void:
	if not _goal.has("at"):
		return
	var at := Weltkarte.spot_of_tile(_goal["at"]) - _offset + Vector2(0, -11.0 - roundf(absf(sin(_time * 3.5)) * 4.0))
	var arrow := PackedVector2Array([at + Vector2(-5, -7), at + Vector2(5, -7), at])
	_view.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -9), at + Vector2(8, -9), at + Vector2(0, 3)]), Color("2a1c10"))
	_view.draw_colored_polygon(arrow, GOLD)


func _draw_player() -> void:
	var at := (_player_at - _offset).round()
	var pulse := fmod(_time, 1.2) / 1.2
	_view.draw_arc(at, 4.0 + pulse * 9.0, 0.0, TAU, 24, Color(1, 1, 1, 1.0 - pulse), 1.0)
	_view.draw_texture_rect_region(HERO, Rect2(at - Vector2(16, 20), Vector2(32, 32)), Rect2(0, 0, 32, 32))


## Wolken im Raster über allem Unbekannten, leicht versetzt.
func _place_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var y := -8.0
	var row := 0
	while y < MAP.get_height() + 12.0:
		var x := -10.0 + (row % 2) * CLOUD_STEP.x / 2.0
		while x < MAP.get_width() + 20.0:
			var at := Vector2(x + rng.randf_range(-4, 4), y + rng.randf_range(-3, 3))
			x += CLOUD_STEP.x
			var region := ""
			var free := false
			for entry: Dictionary in Weltkarte.REGIONS:
				var area: Rect2 = entry["area"]
				var box := Rect2(Weltkarte.spot_of_tile(area.position), area.size * Weltkarte.SCALE)
				if box.grow(CLOUD_GAP).has_point(at):
					region = entry["id"]
					free = entry["flag"] == ""
					if free:
						break
			if not free:
				_clouds.append({"at": at, "region": region, "phase": rng.randf() * TAU, "tint": DEEP_CLOUD})
		y += CLOUD_STEP.y
		row += 1


## Je weiter weg vom Bekannten, desto tiefer liegen die Wolken im Schatten.
func _tint_clouds() -> void:
	var boxes: Array[Rect2] = []
	for entry: Dictionary in Weltkarte.REGIONS:
		if Weltkarte.is_known(entry) and not _opening.has(entry["id"]):
			var area: Rect2 = entry["area"]
			boxes.append(Rect2(Weltkarte.spot_of_tile(area.position), area.size * Weltkarte.SCALE))
	for cloud in _clouds:
		var at: Vector2 = cloud["at"]
		var away := INF
		for box in boxes:
			away = minf(away, at.distance_to(at.clamp(box.position, box.end)))
		cloud["tint"] = Color.WHITE.lerp(DEEP_CLOUD, smoothstep(CLOUD_GAP, 75.0, away))


func _draw_clouds() -> void:
	var known := {}
	for entry: Dictionary in Weltkarte.REGIONS:
		known[entry["id"]] = Weltkarte.is_known(entry)
	var half := CLOUD.get_size() / 2.0
	var view := Rect2(Vector2.ZERO, _view.size).grow(30.0)
	for cloud in _clouds:
		var region: String = cloud["region"]
		var at: Vector2 = cloud["at"] - _offset
		var alpha := 0.93
		if region != "" and known[region]:
			if not _opening.has(region):
				continue
			# Die Wolken ziehen von links nach rechts davon.
			var left: float = Weltkarte.spot_of_tile(Weltkarte.region(region)["area"].position).x
			var t: float = clampf((_time - _opening[region] - (cloud["at"].x - left) / 130.0) / 0.8, 0.0, 1.0)
			if t >= 1.0:
				continue
			alpha *= 1.0 - t
			at += Vector2(26.0, -10.0) * t * t
		if view.has_point(at):
			at.x += sin(_time * 0.5 + cloud["phase"]) * 2.0
			_view.draw_texture(CLOUD, (at - half).round(), Color(cloud["tint"], alpha))


func _text_at(at: Vector2, text: String, color: Color, font_size := 9) -> void:
	var font := get_theme_font(&"font", &"Label")
	var from := (at - Vector2(80, -4)).round()
	_view.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 160, font_size, 4, Color(0.12, 0.08, 0.16, color.a))
	_view.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 160, font_size, color)


# --- Aufbau ----------------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 10
	_panel.offset_right = -10
	_panel.offset_top = 5
	_panel.offset_bottom = -5
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	_panel.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	box.add_child(head)
	head.add_child(ItemInfo._label(GOLD, "Ziel:"))
	_goal_label = ItemInfo._label(Color("f4f0ff"))
	_goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_label.clip_text = true
	head.add_child(_goal_label)
	var close_button := Button.new()
	close_button.text = "X"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(26, 18)
	close_button.pressed.connect(func() -> void:
		_play(preload("res://assets/sounds/ui_close.wav"))
		close())
	head.add_child(close_button)

	_view = Control.new()
	_view.clip_contents = true
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.draw.connect(_draw_map)
	_view.gui_input.connect(_on_view_input)
	# Beim ersten Öffnen stehen die Größen erst einen Moment später fest.
	_view.resized.connect(func() -> void: _center_on(_player_at))
	box.add_child(_view)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 6)
	box.add_child(foot)
	_name_label = ItemInfo._label(GOLD)
	foot.add_child(_name_label)
	_text_label = ItemInfo._label(DIM)
	_text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_label.clip_text = true
	foot.add_child(_text_label)
