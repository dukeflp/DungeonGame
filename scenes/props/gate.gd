extends StaticBody2D
## Stachelgitter eines Kampfraums: fährt hoch, sobald man drin ist, und geht erst
## wieder auf, wenn alle Monster darin besiegt sind.

const OPEN := preload("res://assets/props/stacheln_offen.png")
const CLOSED := preload("res://assets/props/stacheln_zu.png")

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	collision_layer = 0
	_sprite.texture = OPEN


func set_closed(closed: bool) -> void:
	set_deferred(&"collision_layer", 1 if closed else 0)
	_sprite.texture = CLOSED if closed else OPEN
	_sprite.scale = Vector2(1, 1.4 if closed else 0.8)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().call_group(&"level", &"set_blocked", position, closed)
