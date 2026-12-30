extends Control
## Abspann: läuft von unten nach oben durch. Tippen überspringt ihn.

const TITLE_SCREEN := "res://scenes/ui/title_screen.tscn"
const GOLD := Color("ffcf4a")
const TEXT := Color("f4f0ff")
const DIM := Color("a8a0b8")
const SPEED := 17.0
## So schnell läuft er, solange man den Finger auf dem Bildschirm hält.
const FAST := 90.0

## Hierhin geht es nach dem Abspann.
static var back_to := TITLE_SCREEN

var _roll := VBoxContainer.new()
var _holding := false
var _held := 0.0
var _leaving := false

@onready var _fade: ColorRect = $Fade


func _ready() -> void:
	Music.play(&"abspann", 1.0)
	_roll.add_theme_constant_override(&"separation", 3)
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_roll)
	move_child(_roll, _fade.get_index())
	_roll.size.x = minf(size.x - 40.0, 340.0)
	_roll.position = Vector2(roundf((size.x - _roll.size.x) / 2.0), size.y)

	_line("DungeonGame", GOLD, 36)
	_gap(18)
	_line("Grafik, Musik und Geräusche", DIM)
	_line("Ninja Adventure Asset Pack", TEXT, 18)
	_line("von Pixel-boy und AAA")
	_line("pixel-boy.itch.io/ninja-adventure-asset-pack", DIM)
	_line("Lizenz: CC0 1.0", DIM)
	_gap(18)
	_line("Gemacht mit", DIM)
	_line("Godot Engine", TEXT, 18)
	_line("godotengine.org", DIM)
	_gap(22)
	_line("Danke fürs Spielen!", GOLD, 18)
	_gap(90)
	_line("Lizenztext der Godot Engine", DIM)
	_gap(4)
	# Die Lizenz verlangt, dass ihr Text im Spiel zu lesen ist.
	for paragraph in Engine.get_license_text().strip_edges().split("\n\n"):
		_line(paragraph.replace("\n", " "), DIM)
		_gap(4)

	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.6)


func _process(delta: float) -> void:
	if _holding:
		_held += delta
	_roll.position.y -= (FAST if _holding and _held > 0.25 else SPEED) * delta
	if _roll.position.y + _roll.size.y < 0.0:
		_leave()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.is_pressed():
			_holding = true
			_held = 0.0
		else:
			_holding = false
			# Kurz tippen beendet den Abspann, halten spult vor.
			if _held <= 0.25:
				_leave()
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		_leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_leave()


func _line(text: String, color := TEXT, font_size := 9) -> void:
	var label := ItemInfo._label(color, text)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roll.add_child(label)


func _gap(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	_roll.add_child(space)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.5)
	tween.tween_callback(get_tree().change_scene_to_file.bind(back_to))
