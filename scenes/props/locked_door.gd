extends StaticBody2D
## Verschlossenes Tor: braucht einen Schlüssel aus derselben Höhle.
## Mehrere Schlossblöcke nebeneinander gehen gemeinsam auf.

const OPEN_SOUND := preload("res://assets/sounds/geheimnis.wav")

var interact_icon := TouchButton.Icon.KEY
var flag := ""
## Alle Blöcke dieses Tors (auch dieser hier).
var group: Array[Node] = []


func can_interact() -> bool:
	return collision_layer != 0


func interact(_player: Player) -> void:
	var level := get_tree().get_first_node_in_group(&"level") as Level
	if not GameState.use_key(level.name):
		GameState.notice.emit("Verschlossen! Dafür brauchst du einen Schlüssel.", Color("ffb066"))
		return
	GameState.set_flag(flag)
	GameState.notice.emit("Das Tor ist offen!", Color("ffd75e"))
	level.play_sound(OPEN_SOUND)
	for block in group:
		block.call(&"open")


func open() -> void:
	collision_layer = 0
	get_tree().call_group(&"level", &"set_blocked", position, false)
	var tween := create_tween().set_parallel()
	tween.tween_property($Sprite, "position:y", -26.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property($Sprite, "modulate:a", 0.0, 0.2).set_delay(0.3)
	tween.chain().tween_callback(queue_free)
