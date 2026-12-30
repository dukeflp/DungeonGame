class_name Sporenwolke
extends Node2D
## Giftige Wolke: Wer darin steht, wird vergiftet. Verzieht sich nach einer Weile.

const COLOR := Color("9ad24a")

var radius := 36.0
var duration := 2.4
var poison := 3.0

var _time := 0.0
var _puffs: Array[Vector4] = []


static func spawn(near: Node, at: Vector2, size: float, seconds: float, strength: float) -> Sporenwolke:
	var cloud := Sporenwolke.new()
	cloud.position = at
	cloud.radius = size
	cloud.duration = seconds
	cloud.poison = strength
	cloud.z_index = 16
	var level := near.get_tree().get_first_node_in_group(&"level") as Level
	level.ground_fx.add_child(cloud)
	return cloud


func _ready() -> void:
	for i in 11:
		var way := Vector2.from_angle(i * 2.4) * radius * sqrt(i / 11.0) * 0.8
		_puffs.append(Vector4(way.x, way.y, radius * randf_range(0.28, 0.46), randf() * TAU))


func _size() -> float:
	return radius * (0.35 + 0.65 * minf(_time / 0.35, 1.0))


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= duration:
		queue_free()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null and player.is_alive() and _time < duration - 0.4 and player.global_position.distance_to(global_position) < _size():
		player.apply_poison(poison)


func _draw() -> void:
	var fade := clampf((duration - _time) / 0.6, 0.0, 1.0)
	var grow := _size() / radius
	draw_circle(Vector2.ZERO, _size(), Color(COLOR, 0.16 * fade))
	for puff in _puffs:
		var drift := Vector2(cos(_time * 1.6 + puff.w), sin(_time * 1.3 + puff.w)) * 3.0
		draw_circle((Vector2(puff.x, puff.y) * grow + drift).round(), puff.z * grow, Color(COLOR, 0.2 * fade))
	for i in 16:
		# Einzelne Sporen
		var way := Vector2.from_angle(i * 2.4 + _time * 0.5) * _size() * fmod(i * 0.37 + _time * 0.22, 1.0)
		draw_rect(Rect2((way + Vector2(0, -6)).round(), Vector2(2, 2)), Color(0.93, 1.0, 0.6, 0.85 * fade))
