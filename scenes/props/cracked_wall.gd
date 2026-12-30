extends StaticBody2D
## Brüchige Wand: Ein Schwerthieb oder ein Feuerball legt den Geheimgang frei.
## Man erkennt sie an den Rissen.

const RUBBLE_SOUND := preload("res://assets/sounds/aufprall.wav")
const SECRET_SOUND := preload("res://assets/sounds/geheimnis.wav")

var flag := ""
var crack_color := Color("16121e")
var _hits := 0


func _draw() -> void:
	for line: PackedVector2Array in [
		PackedVector2Array([Vector2(-1, -15), Vector2(1, -11), Vector2(-2, -8), Vector2(1, -5), Vector2(-1, -1)]),
		PackedVector2Array([Vector2(1, -11), Vector2(5, -9), Vector2(6, -5)]),
		PackedVector2Array([Vector2(-2, -8), Vector2(-6, -7), Vector2(-7, -3)]),
	]:
		draw_polyline(line, crack_color, 1.0)


func setup(atlas: Texture2D, region: Rect2) -> void:
	var tile := AtlasTexture.new()
	tile.atlas = atlas
	tile.region = region
	$Sprite.texture = tile


func _ready() -> void:
	add_to_group(&"bruechig")


## Ein Pulverfass daneben sprengt sie auf einen Schlag auf.
func blow_up(direction: Vector2) -> void:
	_hits = 1
	take_hit(0, direction)


func take_hit(_damage: int, from_direction: Vector2, _color := Color.WHITE) -> void:
	if collision_layer == 0:
		return
	_hits += 1
	$Rubble.direction = -from_direction
	$Rubble.restart()
	var level := get_tree().get_first_node_in_group(&"level") as Level
	level.play_sound(RUBBLE_SOUND, -8.0)
	if _hits < 2:
		return
	collision_layer = 0
	$Sprite.visible = false
	self_modulate.a = 0.0
	GameState.set_flag(flag)
	GameState.notice.emit("Ein Geheimgang!", Color("ffd75e"))
	level.play_sound(SECRET_SOUND)
	level.set_blocked(position, false)
