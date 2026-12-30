extends Node2D
## Stachelfalle: fährt im Takt aus und ein. Kurz vorher zittert sie als Warnung.

const DOWN := preload("res://assets/props/stacheln_offen.png")
const UP := preload("res://assets/props/stacheln_zu.png")
const PERIOD := 2.6
const UP_TIME := 1.0
const WARN_TIME := 0.45

@export var damage := 2
## Versatz im Takt (0 bis 1), damit nicht alle Fallen gleichzeitig ausfahren.
@export var phase := 0.0

var _time := 0.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_time = phase * PERIOD


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, PERIOD)
	var up := _time < UP_TIME
	_sprite.texture = UP if up else DOWN
	_sprite.position = Vector2(0, -8)
	if _time > PERIOD - WARN_TIME:
		_sprite.position.x = 1.0 if int(_time * 24.0) % 2 == 0 else -1.0
	if not up:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var to := player.global_position - global_position
	if absf(to.x) < 9.0 and to.y > -15.0 and to.y < 2.0:
		# Zurückstoßen, woher die Figur kam, damit sie nicht auf den Stacheln hängt.
		player.take_damage(damage, -player.facing)
