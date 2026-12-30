extends StaticBody2D
## Lagerfeuer: Hier ruht man sich aus. Das füllt die Herzen, speichert das Spiel
## und bringt die besiegten Monster zurück.

var interact_icon := TouchButton.Icon.REST
var spawn_facing := Vector2.DOWN
var light_radius := 92.0

var _time := 0.0


func can_interact() -> bool:
	return true


func interact(_player: Player) -> void:
	get_tree().call_group(&"level", &"rest", self)


## Nach dem Ausruhen oder einem Tod erscheint die Figur vor diesem Feuer.
func spawn_id() -> String:
	return "feuer:" + name


func spawn_position() -> Vector2:
	return position + Vector2(0, 16)


func _process(delta: float) -> void:
	_time += delta
	$Glow.modulate.a = 0.8 + 0.12 * sin(_time * 7.0) + 0.08 * sin(_time * 17.0)
