extends Area2D
## Ausgang einer Höhle: ein Streifen Tageslicht am unteren Rand. Hineinlaufen
## bringt zurück nach draußen.

var target_level := GameState.START_LEVEL
var target_spawn := ""
var spawn_facing := Vector2.UP
var light_radius := 76.0


func _ready() -> void:
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player:
			get_tree().call_group(&"level", &"travel", target_level, target_spawn))


func spawn_id() -> String:
	return "ausgang"


func spawn_position() -> Vector2:
	return position + Vector2(0, -44)


func _draw() -> void:
	# Lichtkegel, nach oben schwächer
	for i in 12:
		var y := -i * 4.0
		var half := 16.0 + i * 1.5
		draw_rect(Rect2(-half, y - 4.0, half * 2.0, 4.0), Color(1.0, 0.95, 0.75, 0.42 * (1.0 - i / 12.0)))
