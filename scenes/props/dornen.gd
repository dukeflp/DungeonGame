extends StaticBody2D
## Dornenhecke: versperrt einen Weg. Schwerter prallen ab, nur Feuer hilft
## (Feuerball, Feuerschwert). Das Feuer springt auf alle Büsche mit derselben
## `flag` über, danach bleibt der Weg für immer frei.

const FLAME := preload("res://assets/fx/explosion.png")
const FIRE_SOUND := preload("res://assets/sounds/brennen.wav")
const SECRET_SOUND := preload("res://assets/sounds/geheimnis.wav")
const BURN_TIME := 1.1

@export var flag := ""

var light_radius := 0.0

var _burning := -1.0
var _sparks := 0.0

static var _hint_at := 0


func _ready() -> void:
	if GameState.has_flag(flag):
		queue_free()
		return
	add_to_group(flag)


func take_hit(_damage: int, from_direction: Vector2, _color := Color.WHITE) -> void:
	if _burning >= 0.0:
		return
	var tween := create_tween()
	tween.tween_property($Sprite, "position", $Sprite.position + from_direction * 2.0, 0.05)
	tween.tween_property($Sprite, "position", $Sprite.position, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Wer mit Feuer trifft, zündet sie gleich danach an. Nur sonst gibt es den Tipp.
	_explain.call_deferred()


func _explain() -> void:
	if _burning >= 0.0 or Time.get_ticks_msec() < _hint_at:
		return
	_hint_at = Time.get_ticks_msec() + 4000
	var how := "Dein Feuerball hilft." if GameState.spell_level(GameState.SPELLS[0]) > 0 else "Feuer würde helfen."
	GameState.notice.emit("Die Dornen sind zu dicht. " + how, Color("ffb066"))


func apply_burn(_total: int) -> void:
	if _burning >= 0.0:
		return
	var level := get_tree().get_first_node_in_group(&"level") as Level
	level.play_sound(FIRE_SOUND, -6.0)
	for bush: Node2D in get_tree().get_nodes_in_group(flag):
		bush.call(&"ignite", bush.global_position.distance_to(global_position) / 60.0)
	GameState.set_flag(flag)
	get_tree().create_timer(2.0, false).timeout.connect(func() -> void:
		GameState.notice.emit("Der Weg ist frei!", Color("ffd75e"))
		if is_instance_valid(level):
			level.play_sound(SECRET_SOUND))


func ignite(delay: float) -> void:
	_burning = -delay
	add_to_group(&"lichter")
	set_process(true)
	await get_tree().create_timer(delay, false).timeout
	_burning = 0.0


func _process(delta: float) -> void:
	if _burning < 0.0:
		return
	_burning += delta
	_sparks -= delta
	light_radius = 70.0 * sin(clampf(_burning / BURN_TIME, 0.0, 1.0) * PI)
	if _sparks <= 0.0:
		_sparks = 0.1
		var at := position + Vector2(randf_range(-13.0, 13.0), randf_range(-24.0, -4.0))
		OneShotFx.spawn(get_parent(), at, FLAME, 9, 0.4)
	$Sprite.modulate = Color.WHITE.lerp(Color(0.12, 0.08, 0.08, 1.0), clampf(_burning / 0.7, 0.0, 1.0))
	$Sprite.modulate.a = clampf((BURN_TIME - _burning) / 0.3, 0.0, 1.0)
	if _burning >= BURN_TIME:
		collision_layer = 0
		get_tree().call_group(&"level", &"set_blocked", position, false)
		get_tree().call_group(&"level", &"set_blocked", position + Vector2(0, -12), false)
		queue_free()
