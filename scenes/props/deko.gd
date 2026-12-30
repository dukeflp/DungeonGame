@tool
class_name Deko
extends StaticBody2D
## Ein Gegenstand als Deko (Zelt, Fass, Teppich …). Im Inspektor das Bild
## einstellen. `solid` = man kann nicht hindurchlaufen.
## Der Ursprung liegt unten in der Mitte, damit die Figur richtig davor
## oder dahinter gezeichnet wird.

@export var texture: Texture2D:
	set(value):
		texture = value
		_apply()
@export var solid := true:
	set(value):
		solid = value
		_apply()
## Wie tief der feste Teil am Boden ist (in Pixeln).
@export var solid_depth := 10.0:
	set(value):
		solid_depth = value
		_apply()

## So weit leuchtet es, wenn es dunkel wird (Laterne), 0 = gar nicht.
@export var light_radius := 0.0

const LIGHT := Color(1.0, 0.78, 0.4, 0.2)


func _ready() -> void:
	_apply()
	if light_radius > 0.0 and not Engine.is_editor_hint():
		add_to_group(&"lichter")


func _apply() -> void:
	if not is_node_ready() or texture == null:
		return
	var size := texture.get_size()
	$Sprite.texture = texture
	$Sprite.centered = false
	$Sprite.position = Vector2(-floorf(size.x / 2.0), -size.y)
	collision_layer = 1 if solid else 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxf(size.x - 4.0, 4.0), solid_depth)
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = Vector2(0, -solid_depth / 2.0)
	$CollisionShape2D.disabled = not solid
