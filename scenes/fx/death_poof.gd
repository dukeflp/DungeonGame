extends Node2D
## Rauchwolke, wenn ein Monster besiegt wird. Spielt einmal ab und verschwindet.

const DURATION := 0.42

var _time := 0.0

@onready var _sprite: Sprite2D = $Sprite


func _process(delta: float) -> void:
	_time += delta
	_sprite.frame = mini(int(_time / DURATION * _sprite.hframes), _sprite.hframes - 1)
	if _time >= DURATION:
		_sprite.visible = false
	if _time >= 1.0:  # warten, bis der Sound fertig ist
		queue_free()
