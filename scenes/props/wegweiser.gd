extends StaticBody2D
## Holzschild: Kommt die Figur näher, erscheint der Text darüber.

const READ_RANGE := 40.0

@export_multiline var text := ""

@onready var _label: Label = $Label


func _ready() -> void:
	_label.text = text
	_label.modulate.a = 0.0


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	var near := player != null and player.global_position.distance_to(global_position) < READ_RANGE
	# Solange groß der Name des Gebiets dasteht, wartet das Schild.
	var hud := get_tree().get_first_node_in_group(&"hud")
	var banner: bool = hud != null and hud.call(&"has_banner")
	_label.modulate.a = move_toward(_label.modulate.a, 1.0 if near and not banner else 0.0, delta * 5.0)
