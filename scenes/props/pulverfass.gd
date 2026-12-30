extends StaticBody2D
## Pulverfass: Ein Treffer zündet die Lunte, kurz darauf kracht es. Die Explosion
## trifft Spieler und Monster, sprengt brüchige Wände auf und zündet Fässer in
## der Nähe. Feuer zündet sofort.

const RADIUS := 42.0
const FUSE := 1.0
const FUSE_BURNING := 0.45
const HURT := 2
const MONSTER_DAMAGE := 34
const COLOR := Color("ffae4a")
const FUSE_SOUND := preload("res://assets/sounds/brennen.wav")
const SPARK := preload("res://assets/fx/explosion.png")
const GROUP := &"pulverfass"

var light_radius := 0.0

var _lit := false
var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	set_process(false)


func take_hit(_damage: int, _from_direction: Vector2, _color := Color.WHITE) -> void:
	ignite(FUSE)


func apply_burn(_total: int) -> void:
	ignite(FUSE_BURNING)


func ignite(seconds: float) -> void:
	if _lit:
		return
	_lit = true
	add_to_group(&"lichter")
	set_process(true)
	GroundBlast.spawn(self, position, RADIUS, seconds, HURT, COLOR)
	get_tree().call_group(&"level", &"play_sound", FUSE_SOUND, -10.0)
	await get_tree().create_timer(seconds, false).timeout
	_explode()


func _process(delta: float) -> void:
	_time += delta
	light_radius = 26.0 + 6.0 * sin(_time * 30.0)
	$Sprite.position.x = sin(_time * 70.0) * 0.8
	$Sprite.modulate = Color.WHITE.lerp(Color(2.0, 1.4, 0.8), 0.5 + 0.5 * sin(_time * 24.0))


func _explode() -> void:
	set_process(false)
	collision_layer = 0
	visible = false
	get_tree().call_group(&"level", &"set_blocked", position, false)
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		if _reaches(monster):
			monster.take_hit(MONSTER_DAMAGE, (monster.global_position - global_position).normalized(), COLOR)
	for wall: Node2D in get_tree().get_nodes_in_group(&"bruechig"):
		if _reaches(wall):
			wall.call(&"blow_up", (wall.global_position - global_position).normalized())
	for keg: Node2D in get_tree().get_nodes_in_group(GROUP):
		if keg != self and _reaches(keg):
			keg.call(&"ignite", 0.25)
	for i in 3:
		OneShotFx.spawn(get_parent(), position + Vector2.from_angle(TAU * i / 3.0 + 0.5) * 20.0, SPARK, 9, 0.4)
	queue_free()


func _reaches(thing: Node2D) -> bool:
	return thing.global_position.distance_to(global_position) <= RADIUS + 6.0
