extends Monster
## Waschbär, der kleine Räuber: Trifft er, klaut er ein paar Münzen und rennt
## damit weg. Wer ihn erwischt, bekommt alles zurück. Sonst kommt er bald wieder.

const COIN_TEXTURE := preload("res://assets/items/muenze.png")
const STEAL_SOUND := preload("res://assets/sounds/diebstahl.wav")
const COIN_COLOR := Color("ffd75e")

## So viele Münzen nimmt er höchstens auf einmal.
@export var steal_max := 7
@export var flee_speed := 86.0
@export var flee_time := 4.5

## Das hat er gerade dabei.
var sack := 0

var _flee_left := 0.0


func _on_player_hit() -> void:
	super()
	var stolen := mini(randi_range(3, steal_max), GameState.coins)
	if stolen <= 0:
		return
	GameState.add_coins(-stolen)
	sack += stolen
	_flee_left = flee_time
	_level.play_sound(STEAL_SOUND, -4.0)
	GameState.notice.emit("Geklaut! %d Münzen weg. Schnapp ihn dir!" % stolen, Color("ffb066"))
	queue_redraw()


func _think(delta: float) -> void:
	if _flee_left <= 0.0 or not _state in [State.CHASE, State.RECOVER]:
		super(delta)
		return
	_flee_left -= delta
	if not _player_alive():
		_flee_left = 0.0
		return
	_run_away(flee_speed)
	if _flee_left <= 0.0 and not _can_see_player and not relentless:
		_enter(State.RETURN)  # entwischt


func _die() -> void:
	coin_drop += sack
	super()


func _update_visuals(delta: float) -> void:
	super(delta)
	if sack > 0:
		queue_redraw()


## Über dem Dieb schwebt eine Münze.
func _draw() -> void:
	if sack > 0 and health > 0:
		var size := float(COIN_TEXTURE.get_height())
		var at := Vector2(-size / 2.0, -34.0 + roundf(sin(_move_time * 6.0)))
		draw_texture_rect_region(COIN_TEXTURE, Rect2(at, Vector2(size, size)), Rect2(0, 0, size, size))
