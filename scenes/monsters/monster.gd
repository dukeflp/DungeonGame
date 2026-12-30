class_name Monster
extends CharacterBody2D
## Grundlage für alle Monster. Jede Monsterart (Schleim, Fledermaus …) ist eine
## eigene Szene, die diese hier erbt und im Inspektor andere Werte einträgt.
##
## Ablauf:
##   Ruhen ⇄ Herumlaufen (in einem kleinen Kreis um den Startpunkt)
##   → sieht die Figur → „!“ und Reaktionszeit → Verfolgen
##   → nah genug → Ausholen → Angriff → kurz Erholen → weiter verfolgen
##   → Figur zu lange aus den Augen oder zu weit weg → zurück nach Hause
##
## Angriffe: Zustoßen (Schleim), Schießen (Irrlicht) oder Aufstampfen (Zyklop).
## Endgegner erben auch hiervon, haben aber einen eigenen Ablauf (boss.gd).

signal died(monster: Monster)

enum Movement {
	WALK,     ## gleichmäßig laufen
	HOP,      ## in Sprüngen hüpfen (Schleim)
	FLUTTER,  ## unruhig flattern (Fledermaus)
}
enum Attack {
	STOSS,    ## mit Anlauf auf die Figur zu
	SCHUSS,   ## hält Abstand und schießt
	STAMPFER, ## schlägt auf den Boden, ein Kreis zeigt vorher, wo es wehtut
}
enum State { IDLE, WANDER, NOTICE, CHASE, WINDUP, LUNGE, RECOVER, RETURN, HURT }

const WORLD_MASK := 1
const DAMAGE_NUMBER := preload("res://scenes/fx/damage_number.tscn")
const DEATH_POOF := preload("res://scenes/fx/death_poof.tscn")
const WISSEN_ORB := preload("res://scenes/pickups/wissen_orb.tscn")
const COIN := preload("res://scenes/pickups/muenze.tscn")
const ICE_CRYSTAL := preload("res://assets/fx/ice_crystal.png")
const SHOT := preload("res://scenes/monsters/enemy_shot.tscn")
const SLAM_SOUND := preload("res://assets/sounds/aufprall.wav")
const ICE_COLOR := Color("8fe3ff")
const FIRE_COLOR := Color("ff9a3c")
## So oft (in Sekunden) tut Brennen weh, jeweils 1 Schaden.
const BURN_TICK := 0.45
## Ab dieser Standfestigkeit lässt sich ein Monster durch Treffer nicht mehr
## beim Ausholen unterbrechen.
const HEAVY := 0.6
## Wasser, Lava und Krüge: hält Läufer auf, aber keine Flieger und keine Blicke.
const LOW_LAYER := 16

@export var display_name := "Monster"

@export_group("Leben und Schaden")
@export var max_health := 10
## Schaden pro Treffer an der Figur (4 = ein ganzes Herz).
@export var contact_damage := 2
## 0 = wird voll zurückgestoßen, 1 = gar nicht.
@export_range(0.0, 1.0) var knockback_resistance := 0.0
## So viele Wissens-Kugeln lässt das Monster fallen, wenn es besiegt wird.
@export var wissen_drop := 2
## So viele Münzen lässt es fallen.
@export var coin_drop := 1

@export_group("Bewegung")
@export var movement := Movement.WALK
## Fliegt über Wasser und Lava.
@export var flies := false
@export var wander_speed := 20.0
@export var chase_speed := 45.0
## So weit läuft das Monster von seinem Startpunkt aus herum.
@export var wander_radius := 40.0

@export_group("Wahrnehmung")
## So weit kann das Monster sehen (Bäume und Wände verdecken die Sicht).
@export var sight_range := 70.0
## So lange braucht es, bis es nach dem Entdecken losläuft.
@export var reaction_time := 0.6
## So lange sucht es weiter, nachdem es die Figur aus den Augen verloren hat.
@export var give_up_time := 3.0
## Weiter als das entfernt es sich nicht von seinem Startpunkt.
@export var leash_range := 160.0

@export_group("Angriff")
@export var attack := Attack.STOSS
## Ab dieser Entfernung zur Figur holt es zum Angriff aus.
@export var attack_range := 22.0
@export var windup_time := 0.4
@export var lunge_speed := 140.0
@export var lunge_time := 0.2
@export var recover_time := 0.6
## So nah muss der Stoß an die Figur kommen, um zu treffen.
@export var hit_range := 14.0
## So hoch springt es beim Hüpfen (nur Anzeige).
@export var hop_height := 4.0
## Ein Treffer macht die Figur so viele Sekunden langsamer (Spinnennetz).
@export var slow_on_hit := 0.0
## Ein Treffer vergiftet die Figur so viele Sekunden lang (Schlange).
@export var poison_on_hit := 0.0
## Schießen: so viele Kugeln auf einmal, aufgefächert.
@export var shot_count := 1
@export var shot_speed := 80.0
@export var shot_color := Color("8fd8ff")
## Aufstampfen: so groß ist der Kreis.
@export var slam_radius := 30.0
## Platzt beim Tod: so groß ist die Explosion, 0 = keine.
@export var burst_radius := 0.0
## So weit leuchtet das Monster in dunklen Höhlen, 0 = gar nicht.
@export var light_radius := 0.0

var health := 0
## In Kampfräumen gibt ein Monster nie auf.
var relentless := false

var _state := State.IDLE
var _state_time := 0.0
var _wait_time := 0.0
var _home := Vector2.ZERO
var _target := Vector2.ZERO
var _facing := Vector2.DOWN
var _player: Player = null
var _can_see_player := false
var _last_seen_position := Vector2.ZERO
var _unseen_time := 0.0
var _sight_timer := 0.0
var _lunge_direction := Vector2.ZERO
var _lunge_has_hit := false
var _knockback := Vector2.ZERO
var _flash_left := 0.0
var _alert_left := 0.0
var _move_time := 0.0
var _hop_height := 0.0
var _stuck_time := 0.0
var _frozen_left := 0.0
var _slow_left := 0.0
var _burn_left := 0
var _burn_time := 0.0
var _crystal: Sprite2D = null
var _blast: GroundBlast = null
var _level: Level = null
var _route_point := Vector2.ZERO
var _route_left := 0.0
## So lange beachtet es die Figur nicht (wenn es nicht an sie herankommt).
var _ignore_left := 0.0
var _shot_wait := 0.0
var _squash_tween: Tween

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _sprite_base: Vector2 = _sprite.position
@onready var _sprite_scale: Vector2 = _sprite.scale
@onready var _material: ShaderMaterial = _sprite.material
@onready var _health_bar: TextureProgressBar = $HealthBar
@onready var _alert: Sprite2D = $Alert
@onready var _alert_sound: AudioStreamPlayer2D = $AlertSound
@onready var _hit_sound: AudioStreamPlayer2D = $HitSound


func _ready() -> void:
	health = max_health
	_home = global_position
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_bar.visible = false
	_alert.visible = false
	_level = get_tree().get_first_node_in_group(&"level") as Level
	if flies:
		collision_mask &= ~LOW_LAYER
	if light_radius > 0.0:
		add_to_group(&"lichter")
	_move_time = randf() * 5.0  # damit nicht alle Monster im Gleichtakt hüpfen
	_enter(State.IDLE)


## true, solange das Monster die Figur bemerkt hat und hinter ihr her ist.
func is_hunting() -> bool:
	return _frozen_left > 0.0 or _state in [
		State.NOTICE, State.CHASE, State.WINDUP, State.LUNGE, State.RECOVER, State.HURT,
	]


## false = gerade nicht zu treffen (Maulwurf unter der Erde). Schwert und Zauber
## zielen dann nicht auf dieses Monster.
func is_targetable() -> bool:
	return health > 0


## Kampfraum: sofort angreifen und nie aufgeben.
func alert() -> void:
	relentless = true
	if _state in [State.IDLE, State.WANDER, State.RETURN] and _frozen_left <= 0.0:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		_last_seen_position = _player.global_position
		_enter(State.NOTICE)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	_update_burn(delta)
	if health <= 0:
		return
	if _frozen_left > 0.0:
		_frozen_left -= delta
		velocity = Vector2.ZERO
		if _frozen_left <= 0.0:
			_thaw()
		_update_visuals(delta)
		return
	_state_time += delta
	_move_time += delta
	_hop_height = 0.0
	_route_left -= delta
	_shot_wait -= delta
	_update_sight(delta)
	_think(delta)

	if _slow_left > 0.0:
		_slow_left -= delta
		if _state != State.HURT:
			velocity *= 0.45
	move_and_slide()
	_update_visuals(delta)


## Was das Monster gerade tut. Endgegner haben hier ihren eigenen Ablauf.
func _think(delta: float) -> void:
	match _state:
		State.IDLE:
			velocity = Vector2.ZERO
			if _can_see_player:
				_enter(State.NOTICE)
			elif _state_time >= _wait_time:
				_enter(State.WANDER)
		State.WANDER:
			_move_towards(_target, wander_speed)
			if _can_see_player:
				_enter(State.NOTICE)
			elif global_position.distance_to(_target) < 3.0 or _is_stuck(delta):
				_enter(State.IDLE)
		State.NOTICE:
			velocity = Vector2.ZERO
			_face(_last_seen_position - global_position)
			if _state_time >= reaction_time:
				_enter(State.CHASE)
		State.CHASE:
			_chase(delta)
		State.WINDUP:
			velocity = Vector2.ZERO
			if _state_time >= windup_time:
				_enter(State.LUNGE)
		State.LUNGE:
			velocity = _lunge_direction * lunge_speed
			_check_lunge_hit()
			if _state_time >= lunge_time:
				_enter(State.RECOVER)
		State.RECOVER:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			if _state_time >= recover_time:
				_enter(State.CHASE)
		State.RETURN:
			_move_towards(_next_point(_home), wander_speed * 1.5)
			if _can_see_player:
				_enter(State.NOTICE)
			elif global_position.distance_to(_home) < 4.0:
				# Erst zu Hause erholt es sich wieder.
				health = max_health
				_health_bar.value = health
				_health_bar.visible = false
				_enter(State.IDLE)
			elif _is_stuck(delta):
				_enter(State.IDLE)
		State.HURT:
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 800.0 * delta)
			if _state_time >= 0.18:
				_enter(State.CHASE)


func _enter(new_state: State) -> void:
	_state = new_state
	_state_time = 0.0
	_stuck_time = 0.0
	match new_state:
		State.IDLE:
			_wait_time = randf_range(1.0, 2.5)
		State.WANDER:
			_target = _home + Vector2.from_angle(randf() * TAU) * randf_range(wander_radius * 0.3, wander_radius)
		State.NOTICE:
			_alert_left = reaction_time + 0.4
			_alert.scale = Vector2(0.4, 0.4)
			create_tween().tween_property(_alert, "scale", Vector2.ONE, 0.15) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_alert_sound.play()
		State.CHASE:
			_unseen_time = 0.0
		State.WINDUP:
			_lunge_direction = (_player.global_position - global_position).normalized()
			_face(_lunge_direction)
			if attack == Attack.STAMPFER:
				_blast = GroundBlast.spawn(self, position + _lunge_direction * 8.0, slam_radius, windup_time, contact_damage)
				_blast.sound = SLAM_SOUND
		State.LUNGE:
			_lunge_has_hit = false
			if attack == Attack.SCHUSS:
				# Auf die Figur zielen, wo sie jetzt ist.
				_lunge_direction = (_player.global_position - global_position).normalized()
				_shoot_fan(_lunge_direction, shot_count, 0.35)
				_shot_wait = recover_time
				_enter(State.CHASE)
			elif attack == Attack.STAMPFER:
				_blast = null
				_enter(State.RECOVER)


func _chase(delta: float) -> void:
	if not _player_alive():
		_enter(State.RETURN)
		return
	if _can_see_player or relentless:
		_unseen_time = 0.0
	else:
		_unseen_time += delta
	var distance := global_position.distance_to(_player.global_position)
	# Zu weit von zu Hause weg: umkehren, aber nicht mitten im Nahkampf.
	var too_far := not relentless and distance > 50.0 and global_position.distance_to(_home) > leash_range
	if _unseen_time > give_up_time or too_far:
		if too_far:
			_ignore_left = 3.0
			_can_see_player = false
		_enter(State.RETURN)
		return
	if attack == Attack.SCHUSS:
		_keep_distance(distance)
	elif _can_see_player and distance <= attack_range:
		_enter(State.WINDUP)
	else:
		_move_towards(_next_point(_last_seen_position), chase_speed)
		if _is_stuck(delta) and not relentless:
			# Kommt nicht heran (Wasser dazwischen): eine Weile in Ruhe lassen.
			_ignore_left = 4.0
			_can_see_player = false
			_enter(State.RETURN)


## Schützen: nicht zu nah heran, nicht zu weit weg, und schießen, sobald es geht.
func _keep_distance(distance: float) -> void:
	if _can_see_player and distance <= attack_range and _shot_wait <= 0.0:
		_enter(State.WINDUP)
		return
	var away := (global_position - _player.global_position).normalized()
	if not _can_see_player or distance > attack_range * 0.9:
		_move_towards(_next_point(_last_seen_position), chase_speed)
	elif distance < attack_range * 0.5:
		_move_towards(global_position + away * 30.0, chase_speed)
	else:
		# Seitlich um die Figur kreisen.
		var side := 1.0 if int(_move_time / 2.5) % 2 == 0 else -1.0
		_move_towards(global_position + away.orthogonal() * side * 30.0, chase_speed * 0.5)
	_face(-away)


## Nächster Punkt auf dem Weg. In Höhlen geht der um Ecken und Wasser herum.
func _next_point(target: Vector2) -> Vector2:
	if _level == null:
		return target
	if _route_left <= 0.0 or global_position.distance_to(_route_point) < 2.0:
		_route_left = 0.2
		_route_point = _level.route(global_position, target, flies)
	return _route_point


func _shoot_fan(direction: Vector2, count: int, spread: float) -> void:
	for i in count:
		_shoot(direction.rotated((i - (count - 1) / 2.0) * spread))


func _shoot(direction: Vector2, speed := shot_speed) -> void:
	var shot: Node2D = SHOT.instantiate()
	shot.set(&"direction", direction)
	shot.set(&"speed", speed)
	shot.set(&"damage", contact_damage)
	shot.set(&"tint", shot_color)
	shot.set(&"shooter", self)
	shot.position = position + direction * 6.0
	_dress_shot(shot)
	get_parent().add_child(shot)


## Manche Monster werfen etwas anderes als leuchtende Kugeln.
func _dress_shot(_shot: Node2D) -> void:
	pass


func _check_lunge_hit() -> void:
	if _lunge_has_hit or not _player_alive():
		return
	if global_position.distance_to(_player.global_position) < hit_range:
		_lunge_has_hit = true
		var hurts := _player.can_be_hurt()
		_player.take_damage(contact_damage, _lunge_direction)
		if slow_on_hit > 0.0:
			_player.apply_slow(slow_on_hit)
		if hurts:
			_on_player_hit()


## Der Stoß hat gesessen. Manche Monster machen dabei noch mehr.
func _on_player_hit() -> void:
	if poison_on_hit > 0.0:
		_player.apply_poison(poison_on_hit)


# --- Bewegung ----------------------------------------------------------------

func _move_towards(point: Vector2, speed: float) -> void:
	var to_point := point - global_position
	if to_point.length() < 1.0:
		velocity = Vector2.ZERO
		return
	var direction := to_point.normalized()
	match movement:
		Movement.WALK:
			velocity = direction * speed
		Movement.HOP:
			# Kurzer Sprung, dann Pause. Im Mittel etwa so schnell wie `speed`.
			var phase := fmod(_move_time, 0.7)
			if phase < 0.3:
				velocity = direction * speed * 2.3
				_hop_height = sin(phase / 0.3 * PI) * hop_height
			else:
				velocity = Vector2.ZERO
		Movement.FLUTTER:
			velocity = direction.rotated(sin(_move_time * 7.0) * 0.7) * speed
	_face(direction)


## Läuft vor der Figur weg, um Hindernisse herum und nicht in Sackgassen.
func _run_away(speed: float) -> void:
	if _route_left <= 0.0 or not _level.is_free(_route_point, flies) or global_position.distance_to(_route_point) < 6.0:
		_route_left = 0.35
		var best := -INF
		var from_player := _player.global_position
		for i in 16:
			var way := Vector2.from_angle(TAU * i / 16.0)
			var reach := 0.0
			while reach < 56.0 and _level.is_free(global_position + way * (reach + 12.0), flies):
				reach += 12.0
			if reach < 12.0:
				continue
			var point := global_position + way * reach
			var score := point.distance_to(from_player) + reach * 0.3 + way.dot(velocity.normalized()) * 10.0
			# Nicht direkt an der Figur vorbei.
			if way.dot((from_player - global_position).normalized()) > 0.6 and global_position.distance_to(from_player) < 60.0:
				score -= 50.0
			if score > best:
				best = score
				_route_point = point
	_move_towards(_route_point, speed)


func _is_stuck(delta: float) -> bool:
	if get_real_velocity().length() < 2.0 and velocity.length() > 0.0:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	return _stuck_time > 0.6


func _face(direction: Vector2) -> void:
	if direction.length() < 0.01:
		return
	if absf(direction.x) > absf(direction.y):
		_facing = Vector2.RIGHT if direction.x > 0.0 else Vector2.LEFT
	else:
		_facing = Vector2.DOWN if direction.y > 0.0 else Vector2.UP


# --- Wahrnehmung ---------------------------------------------------------------

func _update_sight(delta: float) -> void:
	_sight_timer -= delta
	_ignore_left -= delta
	if _sight_timer > 0.0:
		return
	_sight_timer = 0.12
	_can_see_player = _check_sight()
	if _can_see_player or (relentless and _player_alive()):
		_last_seen_position = _player.global_position


func _check_sight() -> bool:
	if not _player_alive() or _ignore_left > 0.0:
		return false
	# Wer schon jagt, sieht weiter.
	var hunting := _state in [State.CHASE, State.WINDUP, State.LUNGE, State.RECOVER, State.HURT]
	var view := sight_range * (4.0 if relentless else 1.6 if hunting else 1.0)
	var eye := global_position + Vector2(0, -6)
	var target := _player.global_position + Vector2(0, -6)
	if eye.distance_to(target) > view:
		return false
	var ray := PhysicsRayQueryParameters2D.create(eye, target, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _player_alive() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()


# --- Treffer und Tod -------------------------------------------------------------

## Wird vom Schwert der Figur aufgerufen. `color` färbt die Schadenszahl
## (die Farbe der Seltenheit des Schwerts).
func take_hit(damage: int, from_direction: Vector2, color := Color("ffeb8c")) -> void:
	if health <= 0:
		return
	health -= damage
	_health_bar.visible = true
	_health_bar.value = health
	_flash_left = 0.1
	_hit_sound.pitch_scale = randf_range(0.9, 1.15)
	_hit_sound.play()
	_spawn_damage_number(damage, color)
	_squash()
	if health <= 0:
		_die()
		return
	# Wer getroffen wird, weiß jetzt, wo die Figur ist – keine Reaktionszeit mehr.
	if _player_alive():
		_last_seen_position = _player.global_position
	_alert_left = 0.0
	_ignore_left = 0.0
	_react_to_hit(damage, from_direction)


## Beim Treffer wird das Monster kurz zusammengedrückt und federt zurück.
func _squash() -> void:
	if _squash_tween != null:
		_squash_tween.kill()
	if _frozen_left > 0.0:
		return
	var soft := 1.0 - 0.6 * knockback_resistance  # schwere Monster geben kaum nach
	_sprite.scale = _sprite_scale * Vector2(1.0 + 0.25 * soft, 1.0 - 0.22 * soft)
	_squash_tween = create_tween()
	_squash_tween.tween_property(_sprite, "scale", _sprite_scale, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _react_to_hit(damage: int, from_direction: Vector2) -> void:
	if _frozen_left > 0.0:
		return  # Eingefroren lässt es sich nicht wegstoßen.
	if knockback_resistance >= HEAVY:
		# Schwere Monster holen einfach weiter aus.
		if _state in [State.IDLE, State.WANDER, State.NOTICE, State.RETURN]:
			_enter(State.CHASE)
		return
	_cancel_blast()
	# Stärkere Treffer stoßen weiter zurück.
	var push := clampf(0.7 + damage * 0.07, 0.8, 1.4)
	_knockback = from_direction * 130.0 * push * (1.0 - knockback_resistance)
	_enter(State.HURT)


# --- Zauber-Wirkungen ----------------------------------------------------------

## Brennen: macht nach und nach `total` Schaden.
func apply_burn(total: int) -> void:
	if health > 0 and total > _burn_left:
		_burn_left = total
		_burn_time = BURN_TICK


## Kälte: eine Weile nur halb so schnell.
func apply_slow(time: float) -> void:
	_slow_left = maxf(_slow_left, time)


## Eingefroren: steht still und kann nicht angreifen. Schwere Monster tauen schneller auf.
func apply_freeze(time: float) -> void:
	if health <= 0:
		return
	_frozen_left = maxf(_frozen_left, time * (1.0 - 0.5 * knockback_resistance))
	_alert_left = 0.0
	_alert.visible = false
	_cancel_blast()
	_sprite.pause()
	if _crystal == null:
		_crystal = Sprite2D.new()
		_crystal.texture = ICE_CRYSTAL
		_crystal.hframes = 9
		_crystal.modulate.a = 0.85
		add_child(_crystal)
	_crystal.position = _sprite_base + Vector2(0, -2)
	_crystal.frame = 1
	create_tween().tween_property(_crystal, "frame", 4, 0.15)


func _thaw() -> void:
	_frozen_left = 0.0
	_sprite.play()
	if _crystal != null:
		var crystal := _crystal
		_crystal = null
		var tween := create_tween()
		tween.tween_property(crystal, "frame", 8, 0.2)
		tween.tween_callback(crystal.queue_free)
	if _player_alive():
		_last_seen_position = _player.global_position
	_enter(State.CHASE)


func _update_burn(delta: float) -> void:
	if _burn_left <= 0:
		return
	_burn_time -= delta
	if _burn_time > 0.0:
		return
	_burn_time = BURN_TICK
	_burn_left -= 1
	health -= 1
	_health_bar.visible = true
	_health_bar.value = health
	_spawn_damage_number(1, FIRE_COLOR)
	if health <= 0:
		_die()


func _spawn_damage_number(damage: int, color: Color) -> void:
	var number: Node2D = DAMAGE_NUMBER.instantiate()
	number.set(&"text", str(damage))
	number.set(&"color", color)
	number.set(&"big", damage >= 7)
	number.position = position + Vector2(randf_range(-3.0, 3.0), minf(_health_bar.offset_top - 6.0, -27.0))
	get_parent().add_child(number)


func _cancel_blast() -> void:
	if _blast != null and is_instance_valid(_blast):
		_blast.queue_free()
	_blast = null


func _die() -> void:
	_cancel_blast()
	if burst_radius > 0.0:
		var burst := GroundBlast.spawn(self, position, burst_radius, 0.8, contact_damage, FIRE_COLOR)
		burst.hurts_monsters = true
	var poof: Node2D = DEATH_POOF.instantiate()
	poof.position = position
	get_parent().add_child(poof)
	_drop(WISSEN_ORB, wissen_drop, 15.0)
	_drop(COIN, coin_drop, 20.0)
	died.emit(self)
	queue_free()


func _drop(scene: PackedScene, count: int, distance: float) -> void:
	var start_angle := randf() * TAU
	for i in count:
		var loot: Node2D = scene.instantiate()
		loot.position = position
		var angle := start_angle + TAU * i / maxf(count, 1) + randf_range(-0.4, 0.4)
		loot.set(&"launch", Vector2.from_angle(angle) * randf_range(distance * 0.5, distance))
		get_parent().add_child.call_deferred(loot)


# --- Darstellung ---------------------------------------------------------------

func _update_visuals(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	# Weiß beim Treffer, sonst eingefärbt durch Eis oder Feuer.
	var tint := Color.WHITE
	var strength := 0.0
	if _flash_left > 0.0:
		strength = 1.0
	elif _frozen_left > 0.0:
		tint = ICE_COLOR
		strength = 0.6
	elif _burn_left > 0:
		tint = FIRE_COLOR
		strength = 0.6 + 0.2 * sin(Time.get_ticks_msec() * 0.02)
	elif _slow_left > 0.0:
		tint = ICE_COLOR
		strength = 0.35
	_material.set_shader_parameter(&"flash", strength)
	_material.set_shader_parameter(&"flash_color", tint)
	if _frozen_left > 0.0:
		return

	var offset := Vector2(0, -_hop_height)
	if movement == Movement.FLUTTER:
		offset.y += sin(_move_time * 9.0) * 1.5
	if _state == State.WINDUP:
		offset.x += (1.0 if int(_state_time * 30.0) % 2 == 0 else -1.0)  # Zittern vor dem Angriff
	_sprite.position = _sprite_base + offset.round()

	var anim := _animation()
	if _sprite.animation != anim:
		_sprite.play(anim)

	_alert_left = maxf(_alert_left - delta, 0.0)
	_alert.visible = _alert_left > 0.0


func _animation() -> String:
	return "idle_" + _direction_name(_facing)


static func _direction_name(dir: Vector2) -> String:
	if dir == Vector2.UP:
		return "up"
	if dir == Vector2.LEFT:
		return "left"
	if dir == Vector2.RIGHT:
		return "right"
	return "down"
