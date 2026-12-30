extends StaticBody2D
## Leuchtkristall: macht die Höhle heller und steht im Weg (aber nicht in der Sicht).

@export var texture: Texture2D
@export var color := Color("7fd0ff")
@export var light_radius := 62.0

var _time := randf() * 6.0


func _ready() -> void:
	$Sprite.texture = texture
	if texture.get_height() > 20:
		$Sprite.position.y = -floorf(texture.get_height() / 2.0)  # Laterne statt Kristall
	$Glow.modulate = color


func _process(delta: float) -> void:
	_time += delta
	$Glow.modulate.a = 0.75 + 0.2 * sin(_time * 1.7)
