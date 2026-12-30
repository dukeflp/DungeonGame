extends Area2D
## Kugel, die ein Monster auf die Figur schießt. Man kann ihr ausweichen oder sie
## mit dem Schwert zurückschlagen. Dann fliegt sie zum Schützen und tut ihm weh.

const LIFE := 4.0
const REFLECT_DAMAGE := 6
const REFLECT_COLOR := Color("fff3a0")
const WORLD_AND_MONSTERS := 5
const BURST := preload("res://assets/fx/spark.png")
const COIN := preload("res://scenes/pickups/muenze.tscn")
const COIN_TEXTURE := preload("res://assets/items/muenze.png")
const REFLECT_SOUND := preload("res://assets/sounds/shield_hit.wav")

var direction := Vector2.DOWN
var speed := 80.0
var damage := 2
var tint := Color("8fd8ff")
var shooter: Node2D = null
var light_radius := 30.0
## Geworfene Münze: Wer sie zurückschlägt, darf sie behalten.
var is_coin := false

var _time := 0.0
var _reflected := false
var _done := false

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	if is_coin:
		_sprite.texture = COIN_TEXTURE
		_sprite.hframes = COIN_TEXTURE.get_width() / COIN_TEXTURE.get_height()
	_sprite.self_modulate = tint
	_sprite.rotation = direction.angle() - PI / 2.0
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_time += delta
	position += direction * speed * delta
	_sprite.frame = int(_time * 12.0) % _sprite.hframes
	if _time > LIFE:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2(0, -6), 6.0, Color(tint, 0.25))


func _on_body_entered(body: Node2D) -> void:
	if _done or body == shooter and not _reflected:
		return
	if _reflected and body is Monster:
		(body as Monster).take_hit(REFLECT_DAMAGE, direction, REFLECT_COLOR)
	elif body is Player:
		(body as Player).take_damage(damage, direction)
	_burst()


## Vom Schwert getroffen: zurück zum Absender!
func take_hit(_damage: int, from_direction: Vector2, _color := Color.WHITE) -> void:
	if _reflected or _done:
		return
	_reflected = true
	_time = 0.0
	direction = from_direction
	if shooter != null and is_instance_valid(shooter):
		direction = (shooter.global_position - global_position).normalized()
	speed = 190.0
	tint = REFLECT_COLOR
	_sprite.self_modulate = tint
	_sprite.rotation = direction.angle() - PI / 2.0
	collision_layer = 0
	set_deferred(&"collision_mask", WORLD_AND_MONSTERS)
	get_tree().call_group(&"level", &"play_sound", REFLECT_SOUND, -4.0)
	queue_redraw()


func _burst() -> void:
	_done = true
	if is_coin and _reflected:
		var coin: Node2D = COIN.instantiate()
		coin.position = position
		coin.set(&"launch", -direction * 14.0)
		get_parent().add_child.call_deferred(coin)
	OneShotFx.spawn(get_parent(), position + Vector2(0, -6), BURST, 9, 0.35).modulate = tint
	queue_free()
