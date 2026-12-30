class_name Npc
extends StaticBody2D
## Jemand zum Reden im Lager. Vor die Person stellen und den Aktionsknopf drücken.
## Schaut der Figur nach und zeigt eine Sprechblase, wenn sie in der Nähe ist.

enum Service { HAENDLER, ZAUBERMEISTER, SCHMIED }

const NOTICE_RANGE := 46.0

@export var service := Service.HAENDLER
@export var display_name := "Händler"
@export var sprite_sheet: Texture2D

var interact_icon := TouchButton.Icon.TALK

var _time := 0.0

@onready var _sprite: Sprite2D = $Sprite
@onready var _bubble: Sprite2D = $Bubble
@onready var _label: Label = $NameLabel


func _ready() -> void:
	_sprite.texture = sprite_sheet
	_label.text = display_name
	_bubble.visible = false


func can_interact() -> bool:
	return true


func interact(_player: Player) -> void:
	get_tree().call_group(&"hud", &"open_service", service)


func _process(delta: float) -> void:
	_time += delta
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var to := player.global_position - global_position
	var near := to.length() < NOTICE_RANGE
	_bubble.visible = near
	_bubble.position.y = -37.0 + roundf(sin(_time * 4.0))
	# Spalten im Bild: unten, oben, links, rechts
	_sprite.frame = 0
	if near and absf(to.x) > absf(to.y) * 1.2:
		_sprite.frame = 3 if to.x > 0.0 else 2
	elif near and to.y < 0.0:
		_sprite.frame = 1
