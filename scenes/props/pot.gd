extends StaticBody2D
## Krug: zerbricht beim ersten Treffer. Manchmal ist etwas drin. Wer verletzt ist,
## findet öfter ein Herz.

const COIN := preload("res://scenes/pickups/muenze.tscn")
const HEART := preload("res://scenes/pickups/herz.tscn")
const WISSEN := preload("res://scenes/pickups/wissen_orb.tscn")
const BREAK_SOUND := preload("res://assets/sounds/zerbrechen.wav")

var _broken := false


func take_hit(_damage: int, from_direction: Vector2, _color := Color.WHITE) -> void:
	if _broken:
		return
	_broken = true
	collision_layer = 0
	$Sprite.visible = false
	$Shards.direction = from_direction
	$Shards.restart()
	get_tree().call_group(&"level", &"set_blocked", position, false)
	get_tree().call_group(&"level", &"play_sound", BREAK_SOUND, -8.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var hurt := player != null and player.health < player.max_health
	var luck := randf()
	if luck < (0.45 if hurt else 0.1):
		_drop(HEART)
	elif luck < 0.65:
		for i in randi_range(1, 3):
			_drop(COIN)
	elif luck < 0.75:
		_drop(WISSEN)
	await get_tree().create_timer(1.2, false).timeout
	queue_free()


func _drop(scene: PackedScene) -> void:
	var loot: Node2D = scene.instantiate()
	loot.position = position
	loot.set(&"launch", Vector2.from_angle(randf() * TAU) * randf_range(4.0, 12.0))
	get_parent().add_child.call_deferred(loot)
