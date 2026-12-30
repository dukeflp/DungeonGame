extends Node2D
## Beute, die ein besiegtes Monster oder ein Krug fallen lässt: eine Kugel „Wissen“,
## eine Münze oder ein Herz (heilt ein ganzes Herz, bleibt liegen, wenn alle voll sind).
## Sie springt heraus, schwebt kurz und fliegt zur Figur, sobald diese nah genug ist.
## Mit Wissen bezahlt man den Zaubermeister, mit Münzen den Händler.

enum Kind { WISSEN, MUENZE, HERZ }

@export var kind := Kind.WISSEN

## Kommt die Figur näher als das, fliegt die Kugel zu ihr.
const MAGNET_RANGE := 44.0
const PICKUP_RANGE := 5.0
const HOVER := -5.0  # so hoch über dem Boden schwebt die Kugel
const LAUNCH_TIME := 0.4

## Wohin die Kugel beim Herausspringen fliegt (vom Monster aus gesehen).
var launch := Vector2.ZERO

enum Phase { LAUNCH, FLOAT, FLY }

var _phase := Phase.LAUNCH
var _time := 0.0
var _start := Vector2.ZERO
var _speed := 0.0
var _shimmer := 0.0
var _player: Player = null

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_start = position
	_shimmer = randf() * 4.0


func _physics_process(delta: float) -> void:
	_time += delta
	_shimmer += delta * 8.0
	_sprite.frame = int(_shimmer) % _sprite.hframes

	match _phase:
		Phase.LAUNCH:
			var t := minf(_time / LAUNCH_TIME, 1.0)
			position = _start + launch * (1.0 - (1.0 - t) * (1.0 - t))
			_sprite.position.y = roundf(HOVER - sin(t * PI) * 10.0)
			if t >= 1.0:
				_phase = Phase.FLOAT
				_time = 0.0
		Phase.FLOAT:
			_sprite.position.y = roundf(HOVER + sin(_time * 4.0))
			if _time > 0.2 and _player_near():
				_phase = Phase.FLY
		Phase.FLY:
			if not _player_alive():
				_phase = Phase.FLOAT
				_speed = 0.0
				return
			_speed = minf(_speed + 600.0 * delta, 240.0)
			var target := _player.global_position
			position = position.move_toward(target, _speed * delta)
			_sprite.position.y = move_toward(_sprite.position.y, -8.0, 30.0 * delta)
			if position.distance_to(target) <= PICKUP_RANGE:
				match kind:
					Kind.WISSEN:
						GameState.add_wissen(1)
					Kind.MUENZE:
						GameState.add_coins(1)
					Kind.HERZ:
						_player.heal(4)
				queue_free()


func _draw() -> void:
	# Kleiner Schatten am Boden
	draw_rect(Rect2(-2, -1, 5, 2), Color(0, 0, 0, 0.25))


func _player_near() -> bool:
	if kind == Kind.HERZ and _player_alive() and _player.health >= _player.max_health:
		return false
	return _player_alive() and global_position.distance_to(_player.global_position) <= MAGNET_RANGE


func _player_alive() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	return _player != null and _player.is_alive()
