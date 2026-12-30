class_name VolumeBar
extends Control
## Lautstärke als zehn Kästchen. Antippen oder mit dem Finger darüberwischen.

signal value_changed(value: int)

const STEPS := 10
const FULL := Color("ffcf4a")
const EMPTY := Color(1, 1, 1, 0.16)
const OFF := Color("ff6a6a")

var value := 0:
	set(new_value):
		value = clampi(new_value, 0, STEPS)
		queue_redraw()

var _dragging := false


func _init() -> void:
	custom_minimum_size = Vector2(120, 22)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.is_pressed()
		if _dragging:
			_set_from((event as InputEventMouseButton).position.x)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_set_from((event as InputEventMouseMotion).position.x)
		accept_event()


## Ganz links (das Kreuz) ist aus, danach ein Kästchen pro Stufe.
func _set_from(x: float) -> void:
	var cell := size.x / (STEPS + 1)
	var wanted := clampi(int(x / cell), 0, STEPS)
	if wanted != value:
		value = wanted
		value_changed.emit(value)


func _draw() -> void:
	var cell := size.x / (STEPS + 1)
	var middle := roundf(size.y / 2.0)
	var cross := Vector2(roundf(cell / 2.0), middle)
	var color := OFF if value == 0 else Color(1, 1, 1, 0.45)
	draw_line(cross + Vector2(-3, -3), cross + Vector2(3, 3), color, 1.0)
	draw_line(cross + Vector2(-3, 3), cross + Vector2(3, -3), color, 1.0)
	for i in STEPS:
		# Die Kästchen werden nach rechts höher.
		var height := 5.0 + i
		var left := roundf(cell * (i + 1))
		draw_rect(Rect2(left, roundf(middle + 7.0 - height), roundf(cell) - 2.0, height), FULL if i < value else EMPTY)
