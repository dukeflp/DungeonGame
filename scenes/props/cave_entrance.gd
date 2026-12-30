class_name CaveEntrance
extends StaticBody2D
## Höhleneingang in der Landschaft: einfach hineinlaufen. Der Ursprung liegt in
## der Türöffnung. Manche Höhlen sind versiegelt, bis ein Endgegner besiegt ist.

@export var title := "Höhle"
@export var texture: Texture2D
@export_file("*.tscn") var target_level := ""
## Bei welchem Eingang man in der Höhle erscheint.
@export var target_spawn := "ausgang"
## Nur offen, wenn das erledigt ist (siehe GameState.flags), leer = immer offen.
@export var required_flag := ""
@export var locked_text := "Versiegelt!"

var spawn_facing := Vector2.DOWN
var light_radius := 0.0

var _open := true
var _hint_left := 0.0

@onready var _label: Label = $NameLabel


func _ready() -> void:
	if texture != null:
		$Sprite.texture = texture
	_label.text = title
	_label.visible = false
	_open = GameState.has_flag(required_flag)
	$Seal.visible = not _open
	$DoorShape.disabled = _open
	$Door.body_entered.connect(_on_body_entered)


func spawn_id() -> String:
	return "eingang:" + name


func spawn_position() -> Vector2:
	return position + Vector2(0, 22)


func _process(delta: float) -> void:
	_hint_left -= delta
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	_label.visible = player != null and player.global_position.distance_to(global_position) < 80.0


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	if _open:
		get_tree().call_group(&"level", &"travel", target_level, target_spawn)
	elif _hint_left <= 0.0:
		_hint_left = 3.0
		GameState.notice.emit(locked_text, Color("ffb066"))
