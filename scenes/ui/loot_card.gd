class_name LootCard
extends Control
## Karte nach dem Öffnen einer Kiste: Was kann das neue Schwert oder der neue
## Schild, und ist es besser als das, was man gerade benutzt? Solange die Karte offen ist, ruht das Spiel.

signal closed

const DIM := Color("a8a0b8")

var _item: ItemData

@onready var _panel: Control = $Panel
@onready var _title: Label = $Panel/VBox/Title
@onready var _info: ItemInfo = $Panel/VBox/Info
@onready var _equip_button: Button = $Panel/VBox/Buttons/EquipButton
@onready var _keep_button: Button = $Panel/VBox/Buttons/KeepButton
@onready var _fanfare: AudioStreamPlayer = $Fanfare
@onready var _equip_sound: AudioStreamPlayer = $EquipSound
@onready var _keep_sound: AudioStreamPlayer = $KeepSound


func _ready() -> void:
	visible = false
	_equip_button.pressed.connect(_on_equip)
	_keep_button.pressed.connect(_on_keep)


func open(item: ItemData) -> void:
	_item = item
	_title.text = "Neuer Schild!" if item is ArmorData else "Neues Schwert!"
	_info.show_item(item, GameState.counterpart(item))
	visible = true
	_fanfare.play()
	# Kurz aufploppen
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.85, 0.85)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 0.15)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _notification(what: int) -> void:
	# Android-Zurück-Geste: Fund in die Tasche, Karte zu.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		_on_keep()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_on_keep()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"attack") or event.is_action_pressed(&"ui_accept"):
		# Am PC: Leertaste/Enter legt den Fund an.
		_on_equip()
		get_viewport().set_input_as_handled()


func _on_equip() -> void:
	GameState.equip(_item)
	GameState.notice.emit("%s angelegt!" % _item.title(), _item.rarity_color())
	_equip_sound.play()
	_close()


func _on_keep() -> void:
	GameState.notice.emit("%s liegt in der Tasche." % _item.title(), DIM)
	_keep_sound.play()
	_close()


func _close() -> void:
	visible = false
	closed.emit()
