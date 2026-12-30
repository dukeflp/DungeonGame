extends Area2D
## Feuerball: fliegt geradeaus und explodiert beim ersten Monster oder Hindernis.
## Die Explosion trifft alle Monster in der Nähe und setzt sie in Brand.

const EXPLOSION := preload("res://assets/fx/explosion.png")
const SPEED := 190.0
const MAX_DISTANCE := 210.0
const BLAST_RADIUS := 26.0
const MONSTER_MASK := 4
const BURN := 2
const COLOR := Color("ff9a3c")

var direction := Vector2.DOWN
var damage := 6
var light_radius := 60.0

var _flown := 0.0
var _time := 0.0
var _done := false
var _blast := CircleShape2D.new()

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_blast.radius = BLAST_RADIUS
	_sprite.rotation = direction.angle() + PI / 2.0  # im Bild fliegt er nach oben
	body_entered.connect(func(_body: Node2D) -> void: _explode.call_deferred())


func _physics_process(delta: float) -> void:
	if _done:
		return
	_time += delta
	_sprite.frame = int(_time * 14.0) % _sprite.hframes
	position += direction * SPEED * delta
	_flown += SPEED * delta
	if _flown >= MAX_DISTANCE:
		_explode()


func _explode() -> void:
	if _done:
		return
	_done = true
	_sprite.visible = false
	$Glow.visible = false
	$ExplosionSound.play()
	OneShotFx.spawn(get_parent(), position + Vector2(0, -8), EXPLOSION, 9, 0.45)
	get_tree().call_group(&"player", &"shake", 0.18, 2.0)

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _blast
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = MONSTER_MASK
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var target: Node2D = hit["collider"] as Node2D
		if target == null or not target.has_method(&"take_hit"):
			continue
		var away := target.global_position - global_position
		target.call(&"take_hit", damage, away.normalized() if away.length() > 4.0 else direction, COLOR)
		if target.has_method(&"apply_burn"):
			target.call(&"apply_burn", BURN)
	await get_tree().create_timer(1.0, false).timeout  # warten, bis der Sound fertig ist
	queue_free()
