extends Boss
## Räuberkönig, der riesige Waschbär unter dem Gutshaus. Er schlägt mit der
## Pranke zu, wirft mit Münzen, springt und rennt die Figur um. Dabei klaut er
## jedes Mal etwas. Nach dem Sieg gibt es alles zurück.
## Wütend wirbelt er durch den Saal, danach ist ihm schwindlig.

const CLAWS := preload("res://assets/fx/krallen.png")
const WHIRL := preload("res://assets/fx/rundum.png")
const CLAW_SOUND := preload("res://assets/sounds/kralle.wav")
const STEAL_SOUND := preload("res://assets/sounds/diebstahl.wav")
const COIN_COLOR := Color("ffd75e")
const CLAW_REACH := 60.0
const CLAW_ANGLE := deg_to_rad(58.0)
const WHIRL_REACH := 34.0
const WHIRL_TIME := 3.2

## So viele Münzen hat er der Figur im Kampf abgenommen.
var sack := 0

var _swipe_at := 0.0
var _dizzy := false


func _attacks() -> Array[StringName]:
	var options: Array[StringName] = [&"sprung", &"muenzwurf", &"sturm"]
	# Ist die Figur nah dran, kommt meistens die Pranke.
	if _player_alive() and global_position.distance_to(_player.global_position) < 80.0:
		options = [&"pranke", &"pranke", &"sprung", &"sturm"]
	if enraged:
		options.append(&"wirbel")
	return options


func _windup_for(attack_name: StringName) -> float:
	match attack_name:
		&"pranke":
			return 0.6
		&"muenzwurf":
			return 0.55
		&"wirbel":
			return 0.9
	return super(attack_name)


func _go(step: Step) -> void:
	super(step)
	if step != Step.REST:
		_dizzy = false


func _think(delta: float) -> void:
	if _step == Step.WINDUP and _attack_name == &"pranke" and _step_time < 0.35:
		_lunge_direction = _to_player()
		_face(_lunge_direction)
	super(delta)


func _act(delta: float) -> void:
	match _attack_name:
		&"pranke":
			var count := 3 if enraged else 1
			var pause := 0.5
			if _progress < count and _step_time >= _progress * pause:
				_progress += 1
				_swipe_at = _step_time
				_swipe()
			elif _progress < count and _step_time > _swipe_at + 0.14:
				# Vor dem nächsten Hieb neu zielen, kurz davor steht die Richtung fest.
				if _progress * pause - _step_time > 0.2:
					_lunge_direction = _to_player()
					_face(_lunge_direction)
			velocity = _lunge_direction * (190.0 if _step_time < _swipe_at + 0.12 else 0.0)
			queue_redraw()
			if _step_time > (count - 1) * pause + 0.35:
				_finish(1.2)
		&"muenzwurf":
			var count := 4 if enraged else 3
			if _progress < count and _step_time >= _progress * 0.42:
				_shoot_fan(_to_player(), 4 + _progress % 2, 0.3)
				_progress += 1
				_level.play_sound(STEAL_SOUND, -12.0)
			if _step_time > count * 0.42 + 0.2:
				_finish(1.2)
		&"wirbel":
			var pace := 60.0 + 34.0 * minf(_step_time / 1.4, 1.0)
			velocity = velocity.move_toward(_to_player() * pace, 190.0 * delta)
			if _player_alive() and global_position.distance_to(_player.global_position) < WHIRL_REACH:
				_player.take_damage(contact_damage, _player.global_position - global_position)
			if _step_time >= _progress * 0.28:
				_progress += 1
				var fx := OneShotFx.spawn(get_parent(), position + Vector2(0, -14), WHIRL, 7, 0.28)
				fx.scale = Vector2(1.35, 1.1)
				fx.modulate = Color("ffb27a")
				_level.play_sound(CLAW_SOUND, -14.0)
			if _step_time > WHIRL_TIME:
				_finish(2.8)
				_dizzy = true
				GameState.notice.emit("Ihm ist schwindlig. Jetzt!", Color("ffd98a"))
		_:
			super(delta)


## Ein Prankenhieb trifft alles, was im Kegel vor ihm steht.
func _swipe() -> void:
	var to := _player.global_position - global_position
	var fx := OneShotFx.spawn(get_parent(), position + Vector2(0, -8) + _lunge_direction * 38.0, CLAWS, 4, 0.26)
	fx.scale = Vector2(2, 2)
	fx.rotation = _lunge_direction.angle() - PI / 2.0
	_level.play_sound(CLAW_SOUND, -2.0)
	get_tree().call_group(&"player", &"shake", 0.12, 1.5)
	if to.length() < CLAW_REACH + 4.0 and absf(_lunge_direction.angle_to(to)) < CLAW_ANGLE + 0.1 or to.length() < 14.0:
		_player.take_damage(contact_damage, _lunge_direction)


## Beim Umrennen greift er gleich in den Münzbeutel.
func _touch_player() -> void:
	var was_hit := _hit_player
	var hurts := _player.can_be_hurt()
	super()
	if _hit_player and not was_hit and hurts:
		var stolen := mini(randi_range(8, 14), GameState.coins)
		if stolen > 0:
			GameState.add_coins(-stolen)
			sack += stolen
			_level.play_sound(STEAL_SOUND, -4.0)
			GameState.notice.emit("Er klaut dir %d Münzen!" % stolen, Color("ffb066"))


func _dress_shot(shot: Node2D) -> void:
	shot.set(&"is_coin", true)


func _die() -> void:
	if _step != Step.DYING and sack > 0:
		GameState.add_coins(sack)
		GameState.notice.emit("Deine %d geklauten Münzen sind wieder da!" % sack, COIN_COLOR)
		sack = 0
	super()


func _animation() -> String:
	match _step:
		Step.ROAR:
			return "charge"
		Step.WINDUP:
			return "idle_down" if _attack_name == &"sprung" else "charge"
		Step.ACT:
			match _attack_name:
				&"sprung":
					return "jump"
				&"pranke", &"wirbel":
					return "attack"
				&"sturm", &"muenzwurf":
					return "charge"
	return "idle_down"


func _update_visuals(delta: float) -> void:
	super(delta)
	if _frozen_left > 0.0:
		return
	if _step == Step.ACT and _attack_name == &"wirbel":
		_sprite.flip_h = int(_step_time * 14.0) % 2 == 0
	elif _dizzy:
		_sprite.rotation = sin(_step_time * 6.0) * 0.12
		queue_redraw()
		return
	elif _step in [Step.WINDUP, Step.ACT]:
		_sprite.flip_h = _lunge_direction.x < 0.0
	_sprite.rotation = 0.0


func _draw() -> void:
	super()
	if _dizzy:
		for i in 3:
			var angle := _step_time * 4.0 + TAU * i / 3.0
			var at := Vector2(cos(angle) * 16.0, -56.0 + sin(angle) * 4.0).round()
			draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 1)), Color("ffe97a"))
			draw_rect(Rect2(at - Vector2(0, 2), Vector2(1, 5)), Color("ffe97a"))
	# Der Kegel zeigt, wo die Pranke gleich hinschlägt.
	var aiming := _step == Step.WINDUP or _step == Step.ACT and _step_time > _swipe_at + 0.14 and _progress < (3 if enraged else 1)
	if _attack_name == &"pranke" and aiming:
		var points := PackedVector2Array([Vector2(0, -4)])
		for i in 13:
			points.append(Vector2(0, -4) + _lunge_direction.rotated(lerpf(-CLAW_ANGLE, CLAW_ANGLE, i / 12.0)) * CLAW_REACH)
		var blink := 0.12 if int(_step_time * 18.0) % 2 == 0 else 0.0
		draw_colored_polygon(points, Color(1.0, 0.45, 0.3, 0.2 + blink))
		points.append(points[0])
		draw_polyline(points, Color(1.0, 0.75, 0.6, 0.8), 1.0)
