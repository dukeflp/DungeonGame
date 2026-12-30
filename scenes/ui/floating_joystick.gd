class_name FloatingJoystick
extends Control
## Schwebender Joystick für Touchscreens.
##
## Er erscheint dort, wo der Daumen innerhalb dieses Bereichs aufsetzt,
## und wandert mit, wenn der Daumen weiter als den Radius zieht.
## Er drückt die Eingabe-Aktionen move_left/right/up/down mit passender Stärke,
## damit die Spielfigur Tastatur und Joystick gleich behandeln kann.

@export var radius := 24.0
@export var knob_radius := 9.0
## Unterhalb dieses Anteils des Radius wird keine Bewegung ausgelöst.
@export_range(0.0, 0.9) var deadzone := 0.15

const BASE_COLOR := Color(1, 1, 1, 0.18)
const RING_COLOR := Color(1, 1, 1, 0.45)
const KNOB_COLOR := Color(1, 1, 1, 0.7)
const HINT_COLOR := Color(1, 1, 1, 0.12)

var _touch_index := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1 and get_global_rect().has_point(touch.position):
			_touch_index = touch.index
			_center = touch.position
			_move_knob(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_move_knob(drag.position)
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# App im Hintergrund oder Spiel angehalten (Tasche offen): Joystick loslassen,
	# damit die Figur danach nicht von allein weiterläuft.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED] and _touch_index != -1:
		_release()


func _move_knob(touch_position: Vector2) -> void:
	var offset := touch_position - _center
	if offset.length() > radius:
		# Joystick zieht hinter dem Daumen her.
		_center = touch_position - offset.limit_length(radius)
		offset = offset.limit_length(radius)
	_knob = _center + offset

	var value := offset / radius
	if value.length() < deadzone:
		value = Vector2.ZERO
	_set_action(&"move_left", maxf(-value.x, 0.0))
	_set_action(&"move_right", maxf(value.x, 0.0))
	_set_action(&"move_up", maxf(-value.y, 0.0))
	_set_action(&"move_down", maxf(value.y, 0.0))
	queue_redraw()


func _release() -> void:
	_touch_index = -1
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	queue_redraw()


static func _set_action(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _draw() -> void:
	if _touch_index == -1:
		# Dezenter Hinweis, wo man den Daumen hinlegen kann.
		var hint := Vector2(radius + 20.0, size.y - radius - 20.0)
		draw_arc(hint, radius, 0.0, TAU, 32, HINT_COLOR, 1.0)
		draw_circle(hint, knob_radius, HINT_COLOR)
		return
	var center := _center - global_position
	var knob := _knob - global_position
	draw_circle(center, radius, BASE_COLOR)
	draw_arc(center, radius, 0.0, TAU, 32, RING_COLOR, 1.0)
	draw_circle(knob, knob_radius, KNOB_COLOR)
