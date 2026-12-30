extends Control
## Siegerbild, wenn man nach dem Räuberkönig ans Tageslicht kommt: Bilanz
## ziehen, dann kommt der Abspann. Danach geht es draußen weiter.

const CREDITS := "res://scenes/ui/credits.tscn"
const CREDITS_SCRIPT := preload("res://scenes/ui/credits.gd")
const VICTORY_SOUND := preload("res://assets/sounds/sieg.wav")
const TICK_SOUND := preload("res://assets/sounds/coin.wav")
const GOLD := Color("ffcf4a")
const DIM := Color("a8a0b8")

var _sound := AudioStreamPlayer.new()

@onready var _fade: ColorRect = $Fade
@onready var _rows: VBoxContainer = $Box/Rows
@onready var _button: Button = $Box/Button


func _ready() -> void:
	Music.stop(0.5)
	_sound.bus = &"Effekte"
	_sound.volume_db = -4.0
	_sound.stream = VICTORY_SOUND
	add_child(_sound)
	$Box/Text.text = "Höhlen und Dorf sind befreit, und der Räuberkönig ist besiegt."
	var rows := [
		["Spielzeit", GameState.play_time_text()],
		["Besiegte Monster", str(GameState.kills)],
		["Herzen", "%d von %d" % [GameState.hearts, GameState.MAX_HEARTS]],
		["Schwert", GameState.equipped.title()],
	]
	if GameState.mode == GameState.Mode.ULTRA:
		rows.append(["Ultra-hart", "Ohne einen einzigen Tod!"])
	else:
		rows.append(["Gestorben", "Kein einziges Mal!" if GameState.deaths == 0 else "%d-mal" % GameState.deaths])
	_button.visible = false
	_button.pressed.connect(_leave)
	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.5)
	_sound.play()
	await get_tree().create_timer(1.4).timeout
	# Die Bilanz erscheint Zeile für Zeile.
	_sound.volume_db = -10.0
	_sound.stream = TICK_SOUND
	for row: Array in rows:
		_add_row(row[0], row[1])
		_sound.pitch_scale = 0.9 + 0.08 * _rows.get_child_count()
		_sound.play()
		await get_tree().create_timer(0.45).timeout
	_button.visible = true


func _add_row(text: String, value: String) -> void:
	var row := HBoxContainer.new()
	var left := ItemInfo._label(DIM, text)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(ItemInfo._label(GOLD, value))
	_rows.add_child(row)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_leave()


func _leave() -> void:
	_button.disabled = true
	CREDITS_SCRIPT.back_to = GameState.level_path
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.5)
	tween.tween_callback(get_tree().change_scene_to_file.bind(CREDITS))
