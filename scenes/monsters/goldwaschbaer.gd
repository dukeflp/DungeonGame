extends Monster
## Der goldene Waschbär hat den Schlüssel und denkt nicht daran, ihn herzugeben.
## Er ist schneller als die Figur, muss aber immer wieder kurz verschnaufen.

const KEY_TEXTURE := preload("res://assets/items/schluessel.png")
const KEY_SOUND := preload("res://assets/sounds/schluessel.wav")
const RUN_TIME := 2.4
const BREATH_TIME := 1.5

var _breath := 0.0
var _run := RUN_TIME


func _think(delta: float) -> void:
	if _state != State.CHASE or not _player_alive():
		super(delta)
		return
	var distance := global_position.distance_to(_player.global_position)
	if _breath > 0.0:
		# Außer Puste: Jetzt ist er leicht zu erwischen.
		_breath -= delta
		velocity = Vector2.ZERO
		_face(_player.global_position - global_position)
		if _breath <= 0.0:
			_run = RUN_TIME
	elif distance < 130.0:
		_run -= delta
		_run_away(chase_speed)
		if _run <= 0.0:
			_breath = BREATH_TIME
	else:
		velocity = Vector2.ZERO
		_face(_player.global_position - global_position)
		if distance > 260.0:
			_enter(State.RETURN)


func _die() -> void:
	super()
	GameState.set_flag("schluessel:" + _level.name)
	GameState.add_key(_level.name)
	_level.play_sound(KEY_SOUND)
	GameState.notice.emit("Der Schlüssel! Damit geht das große Tor auf.", Color("ffd75e"))


func _update_visuals(delta: float) -> void:
	super(delta)
	if _breath > 0.0:
		_sprite.position.y += roundf(sin(_move_time * 16.0) * 0.8)
	queue_redraw()


func _draw() -> void:
	if health > 0:
		draw_texture(KEY_TEXTURE, Vector2(-KEY_TEXTURE.get_width() / 2.0, -38.0 + roundf(sin(_move_time * 5.0) * 1.5)).round())
	if _breath > 0.0:
		for i in 2:
			var t := fmod(_move_time * 1.6 + i * 0.5, 1.0)
			draw_rect(Rect2(Vector2(8 + t * 5.0, -14 - t * 6.0).round(), Vector2(2, 2)), Color(0.75, 0.92, 1.0, 1.0 - t))
