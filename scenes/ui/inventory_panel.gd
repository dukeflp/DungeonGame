class_name InventoryPanel
extends Control
## Die Tasche mit allen Schwertern und Schilden. Etwas antippen zeigt seine
## Werte im Vergleich zu dem, was man gerade benutzt. „Anlegen“ wechselt,
## „Wegwerfen“ (zweimal tippen) macht Platz. Solange die Tasche offen ist, ruht das Spiel.

signal closed

var _slots: Array[InventorySlot] = []
var _selected: ItemData
var _confirm_discard := false

@onready var _panel: Control = $Panel
@onready var _count: Label = $Panel/VBox/Header/Count
@onready var _wissen: Label = $Panel/VBox/Header/WissenLabel
@onready var _coins: Label = $Panel/VBox/Header/CoinLabel
@onready var _close_button: Button = $Panel/VBox/Header/CloseButton
@onready var _grid: GridContainer = $Panel/VBox/Body/Grid
@onready var _info: ItemInfo = $Panel/VBox/Body/Details/Info
@onready var _equip_button: Button = $Panel/VBox/Body/Details/Buttons/EquipButton
@onready var _discard_button: Button = $Panel/VBox/Body/Details/Buttons/DiscardButton
@onready var _open_sound: AudioStreamPlayer = $OpenSound
@onready var _close_sound: AudioStreamPlayer = $CloseSound
@onready var _select_sound: AudioStreamPlayer = $SelectSound
@onready var _equip_sound: AudioStreamPlayer = $EquipSound
@onready var _discard_sound: AudioStreamPlayer = $DiscardSound


func _ready() -> void:
	visible = false
	for i in GameState.BAG_SIZE:
		var slot := InventorySlot.new()
		slot.pressed.connect(_on_slot_pressed.bind(i))
		_grid.add_child(slot)
		_slots.append(slot)
	_close_button.pressed.connect(close)
	_equip_button.pressed.connect(_on_equip)
	_discard_button.pressed.connect(_on_discard)
	GameState.items_changed.connect(_refresh)
	GameState.wissen_changed.connect(_on_wissen_changed)
	_on_wissen_changed(GameState.wissen)
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)


func open() -> void:
	_selected = GameState.equipped
	_refresh()
	visible = true
	_open_sound.play()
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
	_close_sound.play()
	closed.emit()


func _notification(what: int) -> void:
	# Android-Zurück-Geste schließt die Tasche (statt das Spiel zu beenden).
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"inventory") or event.is_action_pressed(&"ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var items := GameState.items
	if not items.has(_selected):
		_selected = GameState.equipped
	for i in _slots.size():
		var item: ItemData = items[i] if i < items.size() else null
		_slots[i].setup(item, item != null and item == _selected, GameState.is_in_use(item))
	_count.text = "%d/%d" % [items.size(), GameState.BAG_SIZE]
	if _selected == null:
		return
	_info.show_item(_selected, GameState.counterpart(_selected))
	var in_use := GameState.is_in_use(_selected)
	_equip_button.disabled = in_use
	_equip_button.text = "Anlegen"
	if in_use:
		_equip_button.text = "In der Hand" if _selected is WeaponData else "Angelegt"
	_discard_button.disabled = in_use
	_confirm_discard = false
	_discard_button.text = "Wegwerfen"


func _on_wissen_changed(amount: int) -> void:
	_wissen.text = str(amount)


func _on_coins_changed(amount: int) -> void:
	_coins.text = str(amount)


func _on_slot_pressed(index: int) -> void:
	if index >= GameState.items.size():
		return
	_selected = GameState.items[index]
	_select_sound.play()
	_refresh()


func _on_equip() -> void:
	GameState.equip(_selected)
	_equip_sound.play()


func _on_discard() -> void:
	if not _confirm_discard:
		# Erst beim zweiten Tippen wirklich wegwerfen.
		_confirm_discard = true
		_discard_button.text = "Sicher?"
		return
	if GameState.discard(_selected):
		_discard_sound.play()
