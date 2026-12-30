class_name PauseMenu
extends Control
## Pause-Menü im Spiel: weiterspielen, letzten Speicherstand laden,
## ganz neu anfangen oder zurück zum Hauptmenü.

signal closed
signal restart_requested
signal reload_requested
signal main_menu_requested

## Knopf, der auf das zweite Tippen wartet.
var _armed: Button = null

var _panel: PanelContainer
var _open_sound: AudioStreamPlayer
var _close_sound: AudioStreamPlayer
var _texts := {}
var _settings: SettingsPanel
var _click: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.65)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -84
	_panel.offset_right = 84
	_panel.offset_top = -88
	_panel.offset_bottom = 88
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(box)
	var title := ItemInfo._label(Color("ffcf4a"), "Pause")
	title.add_theme_font_size_override(&"font_size", 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_add_button(box, "Weiterspielen", close, "")
	_add_button(box, "Einstellungen", _open_settings, "")
	# In „Ultra-hart“ gibt es kein Zurück.
	if GameState.mode != GameState.Mode.ULTRA:
		_add_button(box, "Zurück zum Speicherpunkt", reload_requested.emit, "Sicher? Nochmal tippen")
	_add_button(box, "Ganz neu anfangen", restart_requested.emit, "Sicher? Nochmal tippen")
	_add_button(box, "Hauptmenü", main_menu_requested.emit, "Gespeichert? Nochmal tippen")

	_open_sound = AudioStreamPlayer.new()
	_open_sound.stream = preload("res://assets/sounds/ui_open.wav")
	_open_sound.volume_db = -10.0
	_open_sound.bus = &"Effekte"
	add_child(_open_sound)
	_close_sound = AudioStreamPlayer.new()
	_close_sound.stream = preload("res://assets/sounds/ui_close.wav")
	_close_sound.volume_db = -10.0
	_close_sound.bus = &"Effekte"
	add_child(_close_sound)
	_click = AudioStreamPlayer.new()
	_click.stream = preload("res://assets/sounds/ui_select.wav")
	_click.volume_db = -8.0
	_click.bus = &"Effekte"
	add_child(_click)
	_settings = SettingsPanel.new()
	add_child(_settings)
	_settings.closed.connect(_panel.show)


func open() -> void:
	_disarm()
	_panel.visible = true
	visible = true
	_open_sound.play()


func close() -> void:
	if not visible:
		return
	visible = false
	_close_sound.play()
	closed.emit()


func _open_settings() -> void:
	_disarm()
	_panel.visible = false
	_settings.open()


## Mit `confirm` muss man zweimal tippen, damit nichts aus Versehen verloren geht.
func _add_button(box: Node, text: String, action: Callable, confirm: String) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 22
	_texts[button] = text
	box.add_child(button)
	button.pressed.connect(func() -> void:
		if confirm != "" and _armed != button:
			_disarm()
			_armed = button
			button.text = confirm
			_click.play()
			return
		action.call())


func _disarm() -> void:
	_armed = null
	for button: Button in _texts:
		button.text = _texts[button]


func _notification(what: int) -> void:
	# Sind die Einstellungen offen, schließen sich zuerst nur die.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible and _panel.visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _panel.visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
