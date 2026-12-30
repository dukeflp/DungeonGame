class_name Boss
extends Monster
## Grundlage für Endgegner. Sie schlafen, bis die Figur ihren Raum betritt.
## Dann wechseln sie zwischen Schweben, Ausholen (sie leuchten auf), einem
## Angriff und einer Pause. Die Pause ist der beste Moment zum Zuschlagen.
## Bei halbem Leben werden sie wütend: schneller, neue Angriffe, Helfer.

enum Kind { GEISTERKOENIG, FLAMMENFUERST, RAEUBERKOENIG }
enum Step { SLEEP, ROAR, MOVE, WINDUP, ACT, REST, DYING }

const ROAR_SOUND := preload("res://assets/sounds/boss_bruellen.wav")
const DEATH_SOUND := preload("res://assets/sounds/boss_tod.wav")
const SHOT_SOUND := preload("res://assets/sounds/schuss.wav")
const VICTORY_SOUND := preload("res://assets/sounds/sieg.wav")
const EXPLOSION := preload("res://assets/fx/explosion.png")
## So lange dauert das Ausholen je Angriff.
const WINDUPS := {
	&"ring": 0.75, &"salve": 0.55, &"sturm": 0.85, &"sprung": 0.5,
	&"regen": 0.7, &"faecher": 0.55, &"spirale": 0.9, &"geistersprung": 0.4,
}

@export var kind := Kind.GEISTERKOENIG
@export var subtitle := ""
## Diese Helfer ruft er bei halbem Leben.
@export var minion: PackedScene
@export var minion_count := 2

var enraged := false
## Seine Arena: Hier darf er sich bewegen.
var arena := Rect2()

var _step := Step.SLEEP
var _step_time := 0.0
var _attack_name := &""
var _last_attack := &""
var _progress := 0
var _move_for := 1.0
var _rest_for := 1.0
var _jump_from := Vector2.ZERO
var _jump_to := Vector2.ZERO
var _jump_height := 0.0
var _spin := 0.0
var _hit_player := false


func _ready() -> void:
	super()
	relentless = true
	_health_bar.visible = false
	_health_bar.modulate.a = 0.0  # stattdessen gibt es die große Leiste oben


func is_hunting() -> bool:
	return _step != Step.SLEEP and _step != Step.DYING


## Die Figur hat den Raum betreten.
func wake() -> void:
	if _step == Step.SLEEP:
		_go(Step.ROAR)


func alert() -> void:
	wake()


func _go(step: Step) -> void:
	_step = step
	_step_time = 0.0
	_progress = 0
	_hit_player = false
	velocity = Vector2.ZERO
	match step:
		Step.ROAR:
			_level.play_sound(ROAR_SOUND, -2.0)
			get_tree().call_group(&"player", &"shake", 0.6, 2.0)
			Settings.vibrate(350, 0.5)
		Step.MOVE:
			_move_for = randf_range(0.5, 1.0) if enraged else randf_range(0.9, 1.5)
		Step.WINDUP:
			_attack_name = _choose_attack()
			_last_attack = _attack_name
			_lunge_direction = _to_player()
		Step.REST:
			_attack_name = &""


func _choose_attack() -> StringName:
	var options := _attacks()
	options.erase(_last_attack)
	return options.pick_random()


## Seine Angriffe. Wütend kommt einer dazu.
func _attacks() -> Array[StringName]:
	var options: Array[StringName] = []
	match kind:
		Kind.GEISTERKOENIG:
			options = [&"ring", &"salve", &"sturm"]
			if enraged:
				options.append(&"geistersprung")
		Kind.FLAMMENFUERST:
			options = [&"regen", &"sprung", &"faecher"]
			if enraged:
				options.append(&"spirale")
	return options


func _windup_for(attack_name: StringName) -> float:
	return WINDUPS[attack_name]


func _think(delta: float) -> void:
	_step_time += delta
	if not _player_alive() and _step != Step.DYING:
		velocity = Vector2.ZERO
		return
	if not enraged and is_hunting() and health <= max_health / 2.0:
		_get_angry()
	match _step:
		Step.SLEEP:
			velocity = Vector2.ZERO
		Step.ROAR:
			velocity = Vector2.ZERO
			if _step_time >= 1.5:
				_go(Step.MOVE)
		Step.MOVE:
			_hover()
			if _step_time >= _move_for:
				_go(Step.WINDUP)
		Step.WINDUP:
			velocity = Vector2.ZERO
			if _attack_name == &"sturm" and _step_time < 0.5:
				_lunge_direction = _to_player()  # zielt noch, danach steht die Richtung fest
			queue_redraw()
			if _step_time >= _windup_for(_attack_name) * (0.8 if enraged else 1.0):
				_go_act()
		Step.ACT:
			_act(delta)
		Step.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _step_time >= _rest_for:
				_go(Step.MOVE)
		Step.DYING:
			velocity = Vector2.ZERO


func _go_act() -> void:
	var attack_name := _attack_name
	_go(Step.ACT)
	_attack_name = attack_name
	_step_time = -0.0001  # damit _due(0.0) im ersten Durchlauf stimmt
	queue_redraw()


func _finish(rest: float) -> void:
	_rest_for = rest * (0.75 if enraged else 1.0)
	_jump_height = 0.0
	_sprite.modulate.a = 1.0
	_go(Step.REST)


## Schwebt in mittlerem Abstand um die Figur herum.
func _hover() -> void:
	var to := _player.global_position - global_position
	var distance := to.length()
	var direction := to.normalized()
	var side := direction.orthogonal() * (1.0 if int(_move_time / 3.0) % 2 == 0 else -1.0)
	var wish := side * 0.7
	if distance > 80.0:
		wish += direction
	elif distance < 50.0:
		wish -= direction * 0.6
	velocity = wish.normalized() * chase_speed * (1.35 if enraged else 1.0)
	_face(to)


# --- Angriffe ----------------------------------------------------------------

func _act(_delta: float) -> void:
	match _attack_name:
		&"ring":
			# Kugeln in alle Richtungen. Wütend gleich noch ein zweiter, versetzter Ring.
			if _due(0.0):
				_ring(10 if not enraged else 12, randf() * TAU)
			if enraged and _due(0.5):
				_ring(12, randf() * TAU)
			if _step_time > 0.7:
				_finish(1.1)
		&"salve":
			var count := 5 if enraged else 3
			if _progress < count and _step_time >= _progress * 0.26:
				_progress += 1
				_shoot(_to_player().rotated(randf_range(-0.08, 0.08)), shot_speed * 1.35)
				_level.play_sound(SHOT_SOUND, -10.0)
			if _step_time > count * 0.26 + 0.2:
				_finish(1.0)
		&"sturm":
			# Rast geradeaus, bis eine Wand kommt. Danach ist ihm schwindlig.
			velocity = _lunge_direction * lunge_speed * (1.2 if enraged else 1.0)
			_touch_player()
			var hit_wall := _step_time > 0.1 and get_real_velocity().length() < 30.0
			if hit_wall:
				get_tree().call_group(&"player", &"shake", 0.25, 3.0)
				_level.play_sound(SLAM_SOUND, -4.0)
			if hit_wall or _step_time > lunge_time:
				_finish(1.8 if hit_wall else 1.3)
		&"geistersprung":
			# Löst sich auf und erscheint woanders, mit einem Kugelring.
			_sprite.modulate.a = clampf(absf(_step_time - 0.4) / 0.4, 0.0, 1.0)
			if _due(0.4):
				position = _inside(_player.position + Vector2.from_angle(randf() * TAU) * 72.0)
			if _due(0.8):
				_ring(8, _to_player().angle())
			if _step_time > 1.0:
				_finish(0.7)
		&"regen":
			# Feuer fällt vom Himmel. Die Kreise zeigen, wohin.
			var count := 9 if enraged else 6
			if _progress < count and _step_time >= _progress * 0.16:
				var target := _player.position
				if _progress > 0:
					target += Vector2.from_angle(randf() * TAU) * randf_range(18.0, 70.0)
				_progress += 1
				var blast := GroundBlast.spawn(self, _inside(target), 19.0, 0.95, contact_damage, FIRE_COLOR)
				blast.delay = 0.95
			if _step_time > count * 0.16 + 0.9:
				_finish(0.9)
		&"sprung":
			var air := 0.95
			if _due(0.0):
				_jump_from = position
				_jump_to = _inside(_player.position)
				collision_layer = 0
				GroundBlast.spawn(self, _jump_to, slam_radius, air, contact_damage, FIRE_COLOR).sound = SLAM_SOUND
			var t := clampf(_step_time / air, 0.0, 1.0)
			position = _jump_from.lerp(_jump_to, smoothstep(0.1, 0.95, t))
			_jump_height = sin(t * PI) * 58.0
			if t >= 1.0:
				collision_layer = 4
				_ring(10 if enraged else 6, randf() * TAU)
				_finish(1.5)
		&"faecher":
			if _due(0.0) or _due(0.45) or (enraged and _due(0.9)):
				_shoot_fan(_to_player(), 5, 0.3)
				_level.play_sound(SHOT_SOUND, -8.0)
			if _step_time > (1.2 if enraged else 0.75):
				_finish(1.0)
		&"spirale":
			if _progress == 0:
				_spin = _to_player().angle() + 0.5
			if _progress < 22 and _step_time >= _progress * 0.12:
				_progress += 1
				_spin += 0.24
				for arm in 3:
					_shoot(Vector2.from_angle(_spin + arm * TAU / 3.0), shot_speed * 0.85)
				if _progress % 3 == 0:
					_level.play_sound(SHOT_SOUND, -14.0)
			if _step_time > 2.9:
				_finish(1.6)


## true genau einmal, sobald der Zeitpunkt im Angriff erreicht ist.
func _due(time: float) -> bool:
	return _step_time >= time and _step_time - get_physics_process_delta_time() < time


func _ring(count: int, start: float) -> void:
	for i in count:
		_shoot(Vector2.from_angle(start + TAU * i / count))
	_level.play_sound(SHOT_SOUND, -6.0)


func _touch_player() -> void:
	if not _hit_player and global_position.distance_to(_player.global_position) < hit_range:
		_hit_player = true
		_player.take_damage(contact_damage, _lunge_direction)


func _to_player() -> Vector2:
	return (_player.global_position - global_position).normalized()


func _inside(point: Vector2) -> Vector2:
	var room := arena.grow(-22.0)
	return point.clamp(room.position, room.end) if arena.has_area() else point


# --- Treffer, Wut und Ende -----------------------------------------------------

func take_hit(damage: int, from_direction: Vector2, color := Color("ffeb8c")) -> void:
	if _step in [Step.SLEEP, Step.DYING]:
		return
	super(damage, from_direction, color)


func _react_to_hit(_damage: int, _from_direction: Vector2) -> void:
	pass  # Lässt sich nicht aus der Ruhe bringen.


## Endgegner frieren nur ganz kurz ein.
func apply_freeze(time: float) -> void:
	if _step in [Step.SLEEP, Step.DYING] or _jump_height > 0.0:
		return
	super(time * 0.5)


func _thaw() -> void:
	super()
	_state = State.IDLE


func _get_angry() -> void:
	enraged = true
	_jump_height = 0.0
	collision_layer = 4
	_sprite.modulate.a = 1.0
	if _frozen_left > 0.0:
		_thaw()
	_go(Step.ROAR)
	Music.set_tempo(1.07)
	GameState.notice.emit("%s wird wütend!" % display_name, Color("ff8a6a"))
	if minion == null:
		return
	for i in minion_count:
		var helper: Monster = minion.instantiate()
		helper.position = _inside(position + Vector2.from_angle(TAU * i / minion_count + 0.6) * 46.0)
		helper.coin_drop = 0
		helper.wissen_drop = 1
		get_parent().add_child.call_deferred(helper)
		helper.alert.call_deferred()
		helper.add_to_group(&"helfer")


func _die() -> void:
	if _step == Step.DYING:
		return
	_step = Step.DYING
	_step_time = 0.0
	velocity = Vector2.ZERO
	_jump_height = 0.0
	collision_layer = 0
	_sprite.modulate.a = 1.0
	queue_redraw()
	_level.play_sound(DEATH_SOUND, -2.0)
	Music.stop(0.5)
	# Der letzte Treffer in Zeitlupe.
	_level.freeze(0.9, 0.25)
	Settings.vibrate(500, 0.8)
	# Alles, was noch herumfliegt oder hilft, verschwindet mit ihm.
	for shot in get_tree().get_nodes_in_group(&"lichter"):
		if shot is GroundBlast or shot is Area2D and shot.has_method(&"take_hit"):
			shot.queue_free()
	for helper: Monster in get_tree().get_nodes_in_group(&"helfer"):
		helper.take_hit(9999, Vector2.UP)
	for i in 9:
		_flash_left = 0.1
		var at := position + Vector2(randf_range(-20.0, 20.0), randf_range(-38.0, 2.0))
		OneShotFx.spawn(get_parent(), at, EXPLOSION, 9, 0.4)
		get_tree().call_group(&"player", &"shake", 0.2, 1.5 + i * 0.2)
		await get_tree().create_timer(0.2, false).timeout
	OneShotFx.spawn(get_parent(), position + Vector2(0, -20), EXPLOSION, 9, 0.6).scale = Vector2(3, 3)
	get_tree().call_group(&"player", &"shake", 0.5, 4.0)
	_level.play_sound(VICTORY_SOUND, -4.0)
	super()


func _physics_process(delta: float) -> void:
	if _step == Step.DYING:
		_update_visuals(delta)
		return
	super(delta)


# --- Darstellung ---------------------------------------------------------------

func _draw() -> void:
	# Ansturm: Die Bahn leuchtet auf, bevor er losrast.
	if _step == Step.WINDUP and _attack_name == &"sturm":
		var length := lunge_speed * lunge_time
		var side := _lunge_direction.orthogonal() * 14.0
		var start := Vector2(0, -8)
		var blink := 0.14 if int(_step_time * 16.0) % 2 == 0 else 0.0
		draw_colored_polygon(PackedVector2Array([
			start - side, start + side, start + side + _lunge_direction * length, start - side + _lunge_direction * length,
		]), Color(shot_color, 0.16 + blink))


func _update_visuals(delta: float) -> void:
	super(delta)
	if _frozen_left > 0.0:
		return
	var offset := Vector2(0, sin(_move_time * 3.0) * 2.0 - _jump_height)
	if _step == Step.WINDUP or _step == Step.ROAR or _step == Step.DYING:
		offset.x += 1.0 if int(_step_time * 30.0) % 2 == 0 else -1.0
	_sprite.position = _sprite_base + offset.round()
	_sprite.flip_h = _facing == Vector2.LEFT
	if _flash_left <= 0.0 and _step in [Step.WINDUP, Step.ROAR]:
		# Aufleuchten kündigt den Angriff an.
		_material.set_shader_parameter(&"flash", 0.25 + 0.2 * sin(_step_time * 22.0))
		_material.set_shader_parameter(&"flash_color", shot_color)
	elif _flash_left <= 0.0 and enraged and _burn_left <= 0 and _slow_left <= 0.0:
		_material.set_shader_parameter(&"flash", 0.14 + 0.06 * sin(_move_time * 6.0))
		_material.set_shader_parameter(&"flash_color", Color("ff4030"))
