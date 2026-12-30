extends Node2D
## Geisterwelle der Geisterklinge: fliegt bei jedem Schlag los und geht durch
## alle Monster hindurch.

const SLASH := preload("res://assets/fx/slash_arc.png")
const SPEED := 230.0
const LIFE := 0.5
const HIT_RANGE := 16.0
const COLOR := Color("8fe3ff")

var direction := Vector2.DOWN
var damage := 4
var light_radius := 40.0
## Diese Monster hat schon das Schwert selbst getroffen.
var already_hit: Array[Node] = []

var _time := 0.0
var _hit := {}
var _sprite := Sprite2D.new()


func _ready() -> void:
	for monster in already_hit:
		_hit[monster] = true
	add_to_group(&"lichter")
	_sprite.texture = SLASH
	_sprite.hframes = 6
	_sprite.frame = 2
	_sprite.position = Vector2(0, -6)
	_sprite.rotation = direction.angle() - PI / 2.0
	_sprite.modulate = COLOR
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_time += delta
	position += direction * SPEED * delta
	_sprite.modulate.a = 1.0 - _time / LIFE * 0.7
	_sprite.scale = Vector2.ONE * (1.0 + _time * 0.8)
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		# Große Monster trifft die Welle schon am Rand.
		if not _hit.has(monster) and monster.global_position.distance_to(global_position) < HIT_RANGE + monster.hit_range * 0.4:
			_hit[monster] = true
			monster.take_hit(damage, direction, COLOR)
	if _time >= LIFE or _blocked():
		queue_free()


func _blocked() -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()
