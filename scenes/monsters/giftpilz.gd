extends Monster
## Giftpilz: sieht aus wie ein gewöhnlicher Fliegenpilz, bis jemand zu nahe kommt.
## Dann pustet er eine Wolke Sporen aus, die vergiftet. Er läuft nie weg.

const SPORE_SOUND := preload("res://assets/sounds/sporen.wav")

@export var cloud_radius := 36.0
@export var cloud_time := 2.4

var _asleep := true


func _think(_delta: float) -> void:
	velocity = Vector2.ZERO
	var near := _player_alive() and global_position.distance_to(_player.global_position) <= attack_range
	match _state:
		State.WINDUP:
			if _state_time >= windup_time:
				Sporenwolke.spawn(self, position, cloud_radius, cloud_time, poison_on_hit)
				_level.play_sound(SPORE_SOUND, -6.0)
				_enter(State.RECOVER)
		State.RECOVER:
			if _state_time >= recover_time:
				_enter(State.CHASE)
		State.IDLE, State.WANDER, State.RETURN:
			_asleep = not relentless
			if near:
				_enter(State.WINDUP)
		_:
			if near and _state_time > 0.15:
				_enter(State.WINDUP)
			elif _state_time > 2.0 and not relentless:
				_enter(State.IDLE)
	if _state != State.IDLE:
		_asleep = false


func _animation() -> String:
	return "versteckt" if _asleep else super()


func _update_visuals(delta: float) -> void:
	super(delta)
	if _state == State.WINDUP and _frozen_left <= 0.0:
		# Bläht sich auf.
		var t := clampf(_state_time / windup_time, 0.0, 1.0)
		_sprite.scale = _sprite_scale * Vector2(1.0 + 0.3 * t, 1.0 + 0.18 * t)
	elif _squash_tween == null or not _squash_tween.is_running():
		_sprite.scale = _sprite_scale
