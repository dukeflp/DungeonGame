class_name ServicePanel
extends Control
## Grundlage für die Fenster beim Händler und beim Zaubermeister: Gesicht und
## Sprechzeile oben, zwei Reiter, links die Auswahl, rechts die Einzelheiten.
## Solange das Fenster offen ist, ruht das Spiel.

signal closed

const SLOTS := GameState.BAG_SIZE
const GOLD := Color("ffcf4a")
const COIN_COLOR := Color("ffd75e")
const WISSEN_COLOR := Color("9ee6ff")
const SPEECH := Color("f4f0ff")
const TAB_OFF := Color("a8a0b8")

## Von den Unterklassen in _init gesetzt.
var title := ""
var face: Texture2D
var tab_names: Array[String] = ["", ""]
var currency_icon: Texture2D
var currency_color := Color.WHITE
var voice: AudioStream

var _tab := 0
var _selected := 0
var _confirm := false

var _panel: PanelContainer
var _speech: Label
var _money: Label
var _tabs: Array[Button] = []
var _slots: Array[InventorySlot] = []
var _info: ItemInfo
var _choice_row: HBoxContainer
var _action: Button
var _sounds := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()


func open() -> void:
	_tab = 0
	_selected = 0
	say(_greeting())
	visible = true
	refresh()
	play(&"voice")
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.9, 0.9)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 0.12)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not visible:
		return
	visible = false
	play(&"close")
	closed.emit()


func say(text: String) -> void:
	_speech.text = text


func play(sound: StringName) -> void:
	(_sounds[sound] as AudioStreamPlayer).play()


# --- Das füllen die Unterklassen aus ---------------------------------------------

func _greeting() -> String:
	return ""


func _money_amount() -> int:
	return 0


## Was im gerade offenen Reiter zur Auswahl steht.
func _entries() -> Array:
	return []


func _setup_slot(_slot: InventorySlot, _entry: Resource, _is_selected: bool) -> void:
	pass


## Zeigt die Einzelheiten und beschriftet den Knopf.
func _show_details(_entry: Resource) -> void:
	pass


func _do_action(_entry: Resource) -> void:
	pass


func _on_tab_changed() -> void:
	pass


# --- Ablauf --------------------------------------------------------------------

func refresh() -> void:
	if not visible:
		return
	_money.text = str(_money_amount())
	var entries := _entries()
	_selected = clampi(_selected, 0, maxi(entries.size() - 1, 0))
	for i in SLOTS:
		if i < entries.size():
			_setup_slot(_slots[i], entries[i], i == _selected)
		else:
			_slots[i].setup(null, false, false)
	for i in _tabs.size():
		mark_button(_tabs[i], i == _tab)
	_confirm = false
	_choice_row.visible = false
	var has_entry := not entries.is_empty()
	_info.visible = has_entry
	_action.visible = has_entry
	if has_entry:
		_show_details(entries[_selected])


func set_action(text: String, possible: bool) -> void:
	_action.text = text
	_action.disabled = not possible


## Zeigt, welcher von mehreren Knöpfen gewählt ist: farbig oder grau.
func mark_button(button: Button, chosen: bool, color := Color.WHITE) -> void:
	var box := get_theme_stylebox(&"normal" if chosen else &"disabled", &"Button")
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		button.add_theme_stylebox_override(state, box)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, color if chosen else TAB_OFF.lightened(0.2))


## Beschriftet den Knopf mit dem Preis oder damit, wie viel noch fehlt.
func set_price_action(verb: String, price: int, unit: String) -> void:
	var missing := price - _money_amount()
	if missing == 1:
		set_action("Dir fehlt noch 1 %s" % ("Münze" if unit == "Münzen" else unit), false)
	elif missing > 1:
		set_action("Dir fehlen noch %d %s" % [missing, unit], false)
	else:
		set_action("%s: %d %s" % [verb, price, unit], true)


func _select_tab(index: int) -> void:
	if index == _tab:
		return
	_tab = index
	_selected = 0
	play(&"select")
	_on_tab_changed()
	refresh()


func _select_slot(index: int) -> void:
	if index >= _entries().size():
		return
	_selected = index
	play(&"select")
	refresh()


func _on_action() -> void:
	var entries := _entries()
	if _selected < entries.size():
		_do_action(entries[_selected])


func _notification(what: int) -> void:
	# Android-Zurück-Geste schließt das Fenster.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# --- Aufbau --------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -172
	_panel.offset_right = 172
	_panel.offset_top = -104
	_panel.offset_bottom = 104

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	_panel.add_child(box)

	# Kopf: Gesicht, Name und Geld, Sprechzeile
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	box.add_child(head)
	var portrait := TextureRect.new()
	portrait.texture = face
	portrait.stretch_mode = TextureRect.STRETCH_KEEP
	head.add_child(portrait)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 2)
	head.add_child(right)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 4)
	right.add_child(top)
	var name_label := ItemInfo._label(GOLD, title)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var coin := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = currency_icon
	atlas.region = Rect2(0, 0, 10, 10)
	coin.texture = atlas
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	top.add_child(coin)
	_money = ItemInfo._label(currency_color, "0")
	top.add_child(_money)
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	top.add_child(gap)
	var close_button := _button("X")
	close_button.custom_minimum_size = Vector2(24, 18)
	close_button.pressed.connect(close)
	top.add_child(close_button)
	_speech = ItemInfo._label(SPEECH)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size.y = 18
	right.add_child(_speech)

	# Reiter und Auswahl links, Einzelheiten rechts
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 10)
	box.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 6)
	body.add_child(left)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override(&"separation", 3)
	left.add_child(tab_row)
	for i in tab_names.size():
		var tab := _button(tab_names[i])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 20
		tab.pressed.connect(_select_tab.bind(i))
		tab_row.add_child(tab)
		_tabs.append(tab)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 3)
	grid.add_theme_constant_override(&"v_separation", 3)
	left.add_child(grid)
	for i in SLOTS:
		var slot := InventorySlot.new()
		slot.pressed.connect(_select_slot.bind(i))
		grid.add_child(slot)
		_slots.append(slot)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override(&"separation", 3)
	body.add_child(details)
	_info = ItemInfo.new()
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_child(_info)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override(&"separation", 3)
	details.add_child(_choice_row)
	_action = _button("")
	_action.custom_minimum_size.y = 20
	_action.pressed.connect(_on_action)
	details.add_child(_action)

	_add_sound(&"voice", voice, -8.0)
	_add_sound(&"close", preload("res://assets/sounds/ui_close.wav"), -10.0)
	_add_sound(&"select", preload("res://assets/sounds/ui_select.wav"), -10.0)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	return button


func _add_sound(id: StringName, stream: AudioStream, volume: float) -> void:
	var player := AudioStreamPlayer.new()
	player.bus = &"Effekte"
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	_sounds[id] = player
