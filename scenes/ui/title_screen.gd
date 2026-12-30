extends Node2D
## Hauptmenü. Im Hintergrund zieht langsam die Wiese vorbei.
## „Neues Spiel“ fragt nach dem Spielmodus. Jeder Modus hat seinen eigenen
## Spielstand. Gibt es beide, fragt auch „Weiterspielen“ nach.

const BACKGROUND := GameState.START_LEVEL
const CREDITS := "res://scenes/ui/credits.tscn"
const CREDITS_SCRIPT := preload("res://scenes/ui/credits.gd")
const GOLD := Color("ffcf4a")
const RED := Color("ff6a6a")
const DIM := Color("a8a0b8")
const PAN_SPEED := 9.0
const MODE_TEXTS := [
	"Stirbst du, geht es am letzten Lagerfeuer weiter.",
	"Ein einziges Leben. Stirbst du, ist alles weg.",
]

var _busy := false
var _pan_min := 0.0
var _pan_max := 0.0
var _pan := 0.0
var _direction := 1.0
## Auswahl des Spielmodus: zum Weiterspielen oder für ein neues Spiel.
var _modes: Control
var _mode_title: Label
var _mode_buttons: Array[Button] = []
var _mode_notes: Array[Label] = []
var _choosing_new := false
var _armed := -1
var _settings := SettingsPanel.new()

@onready var _camera: Camera2D = $Camera2D
@onready var _box: Control = $Menu/Box
@onready var _continue: Button = $Menu/Box/ContinueButton
@onready var _new: Button = $Menu/Box/NewButton
@onready var _quit: Button = $Menu/Box/Row/QuitButton
@onready var _save_info: Label = $Menu/Box/SaveInfo
@onready var _fade: ColorRect = $Menu/Fade
@onready var _sound: AudioStreamPlayer = $SelectSound


func _ready() -> void:
	get_tree().paused = false
	Music.play(&"titel")
	_build_background()
	_build_modes()
	_settings.show_credits = true
	_settings.theme = _box.theme
	$Menu.add_child(_settings)
	$Menu.move_child(_settings, _fade.get_index())
	_settings.closed.connect(_box.show)
	_settings.credits_requested.connect(_on_credits)
	$Menu/Box/Row/SettingsButton.pressed.connect(_on_settings)
	$Menu/Version.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	var saves := _saves()
	_continue.visible = not saves.is_empty()
	_save_info.visible = saves.size() == 1
	if saves.size() == 1:
		_save_info.text = _place(saves[0])
	_continue.pressed.connect(_on_continue)
	_new.pressed.connect(_on_new)
	_quit.pressed.connect(func() -> void: get_tree().quit())
	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.5)


func _saves() -> Array[int]:
	var found: Array[int] = []
	for mode: int in [GameState.Mode.NORMAL, GameState.Mode.ULTRA]:
		if GameState.has_save(mode):
			found.append(mode)
	return found


func _place(mode: int) -> String:
	return "%s: %s" % [GameState.MODE_NAMES[mode], GameState.save_place(mode)]


## Nimmt nur Boden, Bäume und Deko aus dem Level, ohne Monster und Figur.
func _build_background() -> void:
	var level: Node = (load(BACKGROUND) as PackedScene).instantiate()
	var entities := level.get_node("Entities")
	for child in entities.get_children():
		if not (child is TileMapLayer or child is Deko):
			entities.remove_child(child)
			child.free()
	var ground := level.get_node("Boden") as TileMapLayer
	var area := ground.get_used_rect()
	for part: Node in [ground, level.get_node_or_null("Bodendeko"), entities]:
		if part != null:
			level.remove_child(part)
			part.owner = null
			$Background.add_child(part)
	level.free()
	var half := get_viewport_rect().size / 2.0
	_pan_min = area.position.x * 16.0 + half.x
	_pan_max = maxf(area.end.x * 16.0 - half.x, _pan_min)
	_pan = _pan_min
	_camera.position = Vector2(_pan, (area.position.y + area.size.y / 2.0) * 16.0 - 8.0)


func _process(delta: float) -> void:
	_pan += PAN_SPEED * delta * _direction
	if _pan >= _pan_max or _pan <= _pan_min:
		_direction = 1.0 if _pan <= _pan_min else -1.0
		_pan = clampf(_pan, _pan_min, _pan_max)
	_camera.position.x = roundf(_pan)


func _notification(what: int) -> void:
	# Android-Zurück-Geste
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if _modes.visible:
			_close_modes()
		elif _box.visible:
			get_tree().quit()  # die Einstellungen schließen sich selbst


# --- Spielmodus wählen -----------------------------------------------------------

func _build_modes() -> void:
	_modes = VBoxContainer.new()
	_modes.name = "Modes"
	_modes.theme = _box.theme
	_modes.add_theme_constant_override(&"separation", 3)
	$Menu.add_child(_modes)
	$Menu.move_child(_modes, _fade.get_index())
	_modes.set_anchors_preset(Control.PRESET_CENTER)
	_modes.offset_left = -130
	_modes.offset_right = 130
	_modes.offset_top = -30
	_modes.offset_bottom = 96
	_modes.visible = false
	_mode_title = ItemInfo._label(Color.WHITE)
	_mode_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modes.add_child(_mode_title)
	for mode: int in [GameState.Mode.NORMAL, GameState.Mode.ULTRA]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.y = 24
		if mode == GameState.Mode.ULTRA:
			# Roter Knopf: Hier geht es um alles.
			for state: StringName in [&"normal", &"hover", &"pressed"]:
				var style := _box.theme.get_stylebox(state, &"Button").duplicate() as StyleBoxTexture
				style.modulate_color = RED
				button.add_theme_stylebox_override(state, style)
		button.pressed.connect(_on_mode.bind(mode))
		_modes.add_child(button)
		_mode_buttons.append(button)
		var note := ItemInfo._label(Color("d8d0e8"))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_color_override(&"font_outline_color", Color(0.1, 0.06, 0.12, 0.9))
		note.add_theme_constant_override(&"outline_size", 3)
		_modes.add_child(note)
		_mode_notes.append(note)
	var back := Button.new()
	back.text = "Zurück"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(90, 22)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_close_modes)
	_modes.add_child(back)


func _open_modes(choosing_new: bool) -> void:
	_choosing_new = choosing_new
	_armed = -1
	_mode_title.text = "Wie willst du spielen?" if choosing_new else "Welches Spiel geht weiter?"
	for mode in _mode_buttons.size():
		_mode_buttons[mode].text = GameState.MODE_NAMES[mode]
		_mode_notes[mode].text = MODE_TEXTS[mode] if choosing_new else GameState.save_place(mode)
	_box.visible = false
	_modes.visible = true
	_sound.play()


func _close_modes() -> void:
	if _busy:
		return
	_modes.visible = false
	_box.visible = true
	_sound.play()


func _on_mode(mode: int) -> void:
	if _busy:
		return
	if not _choosing_new:
		if GameState.load_save(mode):
			_start()
		return
	if GameState.has_save(mode) and _armed != mode:
		# Nicht aus Versehen einen Spielstand überschreiben.
		_armed = mode
		_mode_buttons[mode].text = "Spielstand ersetzen? Nochmal tippen"
		_sound.play()
		return
	GameState.new_game(mode)
	_start()


func _on_continue() -> void:
	var saves := _saves()
	if saves.size() > 1:
		_open_modes(false)
	elif not _busy and saves.size() == 1 and GameState.load_save(saves[0]):
		_start()


func _on_new() -> void:
	if not _busy:
		_open_modes(true)


func _on_settings() -> void:
	if not _busy:
		_box.visible = false
		_settings.open()


func _on_credits() -> void:
	if not _busy:
		CREDITS_SCRIPT.back_to = scene_file_path
		_leave_to(CREDITS)


func _start() -> void:
	_leave_to(GameState.level_path)


func _leave_to(path: String) -> void:
	_busy = true
	_sound.play()
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, 0.35)
	tween.tween_callback(get_tree().change_scene_to_file.bind(path))
