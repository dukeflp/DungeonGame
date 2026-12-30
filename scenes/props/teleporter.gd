extends StaticBody2D
## Magischer Kreis: erscheint, wenn der Endgegner besiegt ist, und bringt die
## Figur zurück nach draußen. Draufstellen und den Aktionsknopf drücken.

var interact_icon := TouchButton.Icon.PORTAL
var target_level := GameState.START_LEVEL
var target_spawn := ""
var light_radius := 60.0

var _time := 0.0


func can_interact() -> bool:
	return true


func interact(_player: Player) -> void:
	get_tree().call_group(&"level", &"travel", target_level, target_spawn)


func _process(delta: float) -> void:
	_time += delta
	$Sprite.modulate = Color(0.7, 0.9, 1.2, 0.75 + 0.25 * sin(_time * 3.0))
