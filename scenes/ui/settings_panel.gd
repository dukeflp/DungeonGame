class_name SettingsPanel
extends Control
## Einstellungen: Musik, Effekte, Vibration und die Mitwirkenden.
## Gibt es im Hauptmenü und im Pause-Menü.

signal closed
signal credits_requested

const TEST_SOUND := preload("res://assets/sounds/coin.wav")

## Die Mitwirkenden gibt es nur im Hauptmenü, nicht mitten im Spiel.
var show_credits := false

var _music := VolumeBar.new()
var _sounds := VolumeBar.new()
var _vibration := Button.new()
var _credits := Button.new()
var _test := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.65)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -104
	panel.offset_right = 104
	panel.offset_top = -78
	panel.offset_bottom = 78
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 5)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	var title := ItemInfo._label(Color("ffcf4a"), "Einstellungen")
	title.add_theme_font_size_override(&"font_size", 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_add_row(box, "Musik", _music)
	_add_row(box, "Effekte", _sounds)
	_vibration.custom_minimum_size = Vector2(120, 22)
	_add_row(box, "Vibration", _vibration)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	box.add_child(buttons)
	var back := Button.new()
	back.text = "Zurück"
	_credits.text = "Mitwirkende"
	for button: Button in [_credits, back]:
		button.custom_minimum_size.y = 24
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	for button: Button in [_credits, back, _vibration]:
		button.focus_mode = Control.FOCUS_NONE

	_test.bus = &"Effekte"
	_test.stream = TEST_SOUND
	_test.volume_db = -12.0
	add_child(_test)
	_music.value_changed.connect(func(value: int) -> void: Settings.music_volume = value)
	_sounds.value_changed.connect(_on_sounds_changed)
	_vibration.pressed.connect(_on_vibration)
	_credits.pressed.connect(credits_requested.emit)
	back.pressed.connect(close)


func open() -> void:
	_music.value = Settings.music_volume
	_sounds.value = Settings.sound_volume
	_credits.visible = show_credits
	_update_vibration()
	Music.duck_in_menus = false
	visible = true
	_test.play()


func close() -> void:
	if not visible:
		return
	visible = false
	Music.duck_in_menus = true
	_test.play()
	closed.emit()


func _exit_tree() -> void:
	Music.duck_in_menus = true


func _add_row(box: Node, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var label := ItemInfo._label(ItemInfo.TEXT, text)
	label.custom_minimum_size.x = 56
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	box.add_child(row)


func _on_sounds_changed(value: int) -> void:
	Settings.sound_volume = value
	_test.play()  # gleich hören, wie laut das ist


func _on_vibration() -> void:
	Settings.vibration = not Settings.vibration
	_update_vibration()
	Settings.vibrate(120)
	_test.play()


func _update_vibration() -> void:
	_vibration.text = "An" if Settings.vibration else "Aus"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
