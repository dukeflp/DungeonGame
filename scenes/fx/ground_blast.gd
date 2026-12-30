class_name GroundBlast
extends Node2D
## Warnkreis auf dem Boden: Er füllt sich, dann kracht es. Wer dann noch
## darin steht, bekommt Schaden.

const EXPLOSION := preload("res://assets/fx/explosion.png")
const SMOKE := preload("res://assets/fx/smoke.png")
const EXPLOSION_SOUND := preload("res://assets/sounds/explosion.wav")

var radius := 30.0
var delay := 0.7
var damage := 2
var color := Color("ff6a4a")
var hurts_monsters := false
var sound: AudioStream = EXPLOSION_SOUND
var light_radius := 0.0
## Erde statt Feuer: Es staubt nur, in der Farbe des Kreises.
var dusty := false

var _time := 0.0


## `near` ist irgendein Knoten im Level. Der Kreis liegt unter allen Figuren.
static func spawn(near: Node, at: Vector2, size: float, seconds: float, hurt: int, tint := Color("ff6a4a")) -> GroundBlast:
	var blast := GroundBlast.new()
	blast.position = at
	blast.radius = size
	blast.delay = seconds
	blast.damage = hurt
	blast.color = tint
	blast.light_radius = size + 14.0
	var level := near.get_tree().get_first_node_in_group(&"level") as Level
	level.ground_fx.add_child(blast)
	return blast


func _ready() -> void:
	add_to_group(&"lichter")


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= delay:
		_explode()


func _draw() -> void:
	var t := clampf(_time / delay, 0.0, 1.0)
	var blink := 0.12 if t > 0.7 and int(_time * 20.0) % 2 == 0 else 0.0
	draw_circle(Vector2.ZERO, radius, Color(color, 0.24 + blink))
	draw_circle(Vector2.ZERO, radius * t, Color(color, 0.42 + blink))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color.lightened(0.3), 0.95), 1.0)


func _explode() -> void:
	set_physics_process(false)
	queue_free()
	var tree := get_tree()
	var player := tree.get_first_node_in_group(&"player") as Player
	if player != null and player.global_position.distance_to(global_position) <= radius + 2.0:
		player.take_damage(damage, player.global_position - global_position)
	if hurts_monsters:
		for monster: Monster in tree.get_nodes_in_group(&"monsters"):
			if monster.global_position.distance_to(global_position) <= radius + 4.0:
				monster.take_hit(damage * 4, (monster.global_position - global_position).normalized(), color)
	var level := tree.get_first_node_in_group(&"level") as Level
	level.play_sound(sound, -8.0)
	var parent := player.get_parent() if player != null else get_parent()
	if dusty:
		for i in 7:
			var puff := OneShotFx.spawn(parent, position + Vector2(0, -4) + Vector2.from_angle(TAU * i / 7.0) * radius * Vector2(0.7, 0.5), SMOKE, 6, 0.4)
			puff.modulate = color.lightened(0.35)
	else:
		var fx := OneShotFx.spawn(parent, position + Vector2(0, -6), EXPLOSION, 9, 0.4)
		fx.scale = Vector2.ONE * clampf(radius / 20.0, 1.0, 3.0)
	tree.call_group(&"player", &"shake", 0.15, 1.5)
