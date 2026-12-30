class_name Darkness
extends Node2D
## Dunkelheit in Höhlen. Alles in der Gruppe „lichter“ mit einer Eigenschaft
## `light_radius` macht ein Loch hinein: die Figur, Feuer, Kristalle, Kugeln …

const MAX_LIGHTS := 32
const MARGIN := 24.0

var dark := Color(0.03, 0.03, 0.09, 0.8)

## Feste Lichter ohne eigenen Knoten (Lava): x, y, Reichweite.
var fixed_lights: Array[Vector3] = []

var _time := 0.0


func _ready() -> void:
	z_index = 60
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://assets/shaders/darkness.gdshader")
	material = shader
	set_dark(dark)


## Ändert, wie dunkel es ist. Ganz ohne Deckkraft wird nichts gezeichnet.
func set_dark(color: Color) -> void:
	dark = color
	visible = color.a > 0.01
	if material != null:
		(material as ShaderMaterial).set_shader_parameter(&"dark", color)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d()
	if camera == null or not visible:
		return
	var size := get_viewport_rect().size + Vector2(MARGIN, MARGIN) * 2.0
	var view := Rect2((camera.get_screen_center_position() - size / 2.0).floor(), size)
	position = view.position

	var lights := PackedVector3Array()
	for node: Node2D in get_tree().get_nodes_in_group(&"lichter"):
		var radius: float = node.get(&"light_radius")
		var at := node.global_position + Vector2(0, -8)
		if radius > 0.0 and lights.size() < MAX_LIGHTS and view.grow(radius).has_point(at):
			# Leichtes Flackern
			radius += sin(_time * 5.0 + at.x) * radius * 0.015
			lights.append(Vector3(at.x, at.y, radius))
	for light in fixed_lights:
		if lights.size() < MAX_LIGHTS and view.grow(light.z).has_point(Vector2(light.x, light.y)):
			lights.append(light + Vector3(0, 0, sin(_time * 2.0 + light.x) * 1.5))
	var count := lights.size()
	lights.resize(MAX_LIGHTS)
	(material as ShaderMaterial).set_shader_parameter(&"lights", lights)
	(material as ShaderMaterial).set_shader_parameter(&"light_count", count)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size + Vector2(MARGIN, MARGIN) * 2.0), Color.WHITE)
