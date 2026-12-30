extends Node2D
## Frostwelle: ein Ring aus Eis breitet sich um die Figur aus. Jedes Monster,
## das er erreicht, bekommt Schaden und friert ein.

const RADIUS := 72.0
const TIME := 0.4
const COLOR := Color("8fe3ff")

var damage := 2
var freeze_time := 2.0

var _time := 0.0
var _hit := {}


func _physics_process(delta: float) -> void:
	_time += delta
	if _time <= TIME + delta:
		var reach := _radius()
		for monster: Node2D in get_tree().get_nodes_in_group(&"monsters"):
			if _hit.has(monster) or monster.global_position.distance_to(global_position) > reach:
				continue
			_hit[monster] = true
			# Erst einfrieren, dann treffen: So wird das Monster nicht weggestoßen.
			monster.call(&"apply_freeze", freeze_time)
			monster.call(&"take_hit", damage, (monster.global_position - global_position).normalized(), COLOR)
	queue_redraw()
	if _time >= 1.2:  # warten, bis der Sound fertig ist
		queue_free()


func _radius() -> float:
	var t := minf(_time / TIME, 1.0)
	return RADIUS * (1.0 - (1.0 - t) * (1.0 - t))


func _draw() -> void:
	var fade := clampf(1.0 - (_time - TIME * 0.6) / 0.35, 0.0, 1.0)
	if fade <= 0.0:
		return
	var r := _radius()
	draw_circle(Vector2.ZERO, r, Color(COLOR, 0.16 * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1, 1, 1, 0.9 * fade), 2.0)
	draw_arc(Vector2.ZERO, maxf(r - 5.0, 1.0), 0.0, TAU, 48, Color(COLOR, 0.7 * fade), 3.0)
	# Eissplitter auf dem Ring
	for i in 14:
		var dir := Vector2.from_angle(TAU * i / 14.0 + 0.2)
		var p := (dir * (r - 2.0)).round()
		draw_rect(Rect2(p - Vector2(1, 4), Vector2(3, 6)), Color(0.85, 0.97, 1.0, fade))
		draw_rect(Rect2(p - Vector2(0, 6), Vector2(1, 9)), Color(1, 1, 1, fade))
