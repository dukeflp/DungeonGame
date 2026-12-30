class_name TouchButton
extends Control
## Runder Knopf für Touchscreens, der eine Eingabe-Aktion drückt.
## Funktioniert mit mehreren Fingern gleichzeitig (laufen und schlagen).

## Beim Antippen (z. B. für Knöpfe ohne Aktion wie die Tasche).
signal pressed

enum Icon { NONE, SWORD, SPELL, CHEST, TALK, REST, MENU, KEY, PORTAL }

## Diese Eingabe-Aktion wird gedrückt gehalten. Leer lassen für reine Knöpfe.
@export var action: StringName = &"attack"
@export var icon: Icon = Icon.NONE:
	set(value):
		icon = value
		queue_redraw()
## Bild statt gezeichnetem Symbol (wird mittig gezeichnet).
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Ausgegraute Knöpfe sind Platzhalter für spätere Fähigkeiten.
@export var enabled := true:
	set(value):
		enabled = value
		queue_redraw()

## Abklingzeit als dunkler Kreisausschnitt: 1 = gerade benutzt, 0 = bereit.
var cooldown := 0.0:
	set(value):
		if value != cooldown:
			cooldown = value
			queue_redraw()
## Zahl über dem Knopf, z. B. die restlichen Sekunden.
var badge := "":
	set(value):
		if value != badge:
			badge = value
			queue_redraw()

## Roter Punkt mit Ausrufezeichen am Rand: Hier gibt es etwas Neues.
var alert := false:
	set(value):
		if value != alert:
			alert = value
			queue_redraw()

const FILL := Color(1, 1, 1, 0.2)
const FILL_PRESSED := Color(1, 1, 1, 0.45)
const RING := Color(1, 1, 1, 0.55)
const ICON_COLOR := Color(1, 1, 1, 0.9)
const DISABLED_ALPHA := 0.35
const ALERT_COLOR := Color("e5484d")
const COOLDOWN_SHADE := Color(0.04, 0.03, 0.08, 0.7)

var _touch_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch):
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed and _touch_index == -1 and enabled and _contains(touch.position):
		_touch_index = touch.index
		if action != &"":
			Input.action_press(action)
		get_viewport().set_input_as_handled()
		queue_redraw()
		pressed.emit()
	elif not touch.pressed and touch.index == _touch_index:
		_release()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Spiel angehalten (Tasche offen) oder App im Hintergrund: Knopf loslassen,
	# sonst bliebe er gedrückt, weil das Loslassen nicht mehr ankommt.
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and _touch_index != -1:
		_release()


func _release() -> void:
	_touch_index = -1
	if action != &"":
		Input.action_release(action)
	queue_redraw()


func _contains(point: Vector2) -> bool:
	# Etwas großzügiger als der sichtbare Kreis, damit man ihn leicht trifft.
	var r := minf(size.x, size.y) * 0.5
	return point.distance_to(global_position + size * 0.5) <= r + 6.0


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	var alpha := 1.0 if enabled else DISABLED_ALPHA
	var fill := FILL_PRESSED if _touch_index != -1 else FILL
	draw_circle(c, r, Color(fill, fill.a * alpha))
	draw_arc(c, r, 0.0, TAU, 32, Color(RING, RING.a * alpha), 1.0)
	var ic := Color(ICON_COLOR, ICON_COLOR.a * alpha)
	if texture != null:
		draw_texture(texture, (c - texture.get_size() / 2.0).floor(), Color(1, 1, 1, alpha))
		_draw_cooldown(c, r)
		return
	match icon:
		Icon.SWORD:
			var s := r * 0.55
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), ic, 2.0)        # Klinge
			draw_line(c + Vector2(-s * 0.8, s * 0.2), c + Vector2(-s * 0.2, s * 0.8), ic, 2.0)  # Parierstange
		Icon.SPELL:
			var s := r * 0.45
			draw_line(c + Vector2(0, -s), c + Vector2(0, s), ic, 1.0)
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), ic, 1.0)
			draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), ic)
		Icon.CHEST:
			# Offene Truhe: Kasten, aufgeklappter Deckel, Schloss
			var s := roundf(r * 0.5)
			draw_rect(Rect2(c + Vector2(-s, -1), Vector2(2 * s, s + 1)), ic, false, 1.0)
			draw_line(c + Vector2(-s, -1), c + Vector2(-s + 2, -s - 1), ic, 1.0)
			draw_line(c + Vector2(-s + 2, -s - 1), c + Vector2(s + 2, -s - 1), ic, 1.0)
			draw_line(c + Vector2(s + 2, -s - 1), c + Vector2(s, -1), ic, 1.0)
			draw_rect(Rect2(c + Vector2(-1, 1), Vector2(2, 2)), ic)
		Icon.TALK:
			# Sprechblase mit drei Punkten
			var s := roundf(r * 0.5)
			draw_rect(Rect2(c + Vector2(-s, -s + 1), Vector2(2 * s, s * 1.3)), ic)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.5, s * 0.3), c + Vector2(s * 0.2, s * 0.3), c + Vector2(-s * 0.5, s * 0.95),
			]), ic)
			for i in 3:
				draw_rect(Rect2(c + Vector2(-s * 0.5 + i * s * 0.5 - 1, -s * 0.45), Vector2(2, 2)), Color(0.1, 0.08, 0.14, 0.9))
		Icon.REST:
			# Lagerfeuer: Flamme über zwei Holzscheiten
			var s := r * 0.5
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 1.2), c + Vector2(s * 0.6, -s * 0.1), c + Vector2(s * 0.35, s * 0.5),
				c + Vector2(-s * 0.35, s * 0.5), c + Vector2(-s * 0.6, -s * 0.1),
			]), Color(1, 0.75, 0.35, ic.a))
			draw_line(c + Vector2(-s, s * 1.1), c + Vector2(s, s * 0.6), ic, 2.0)
			draw_line(c + Vector2(-s, s * 0.6), c + Vector2(s, s * 1.1), ic, 2.0)
		Icon.KEY:
			# Schlüssel: Ring, Schaft und Bart
			var s := roundf(r * 0.5)
			draw_arc(c + Vector2(-s * 0.6, 0), s * 0.45, 0.0, TAU, 16, ic, 2.0)
			draw_line(c + Vector2(-s * 0.1, 0), c + Vector2(s * 1.1, 0), ic, 2.0)
			draw_line(c + Vector2(s * 0.6, 0), c + Vector2(s * 0.6, s * 0.5), ic, 2.0)
			draw_line(c + Vector2(s, 0), c + Vector2(s, s * 0.6), ic, 2.0)
		Icon.PORTAL:
			# Wirbel
			for i in 3:
				var s := r * (0.22 + 0.17 * i)
				draw_arc(c, s, i * 2.1, i * 2.1 + 4.4, 20, Color(0.7, 0.9, 1.0, ic.a), 1.5)
		Icon.MENU:
			for i in 3:
				draw_rect(Rect2(c + Vector2(-5, -5 + i * 4), Vector2(10, 2)), ic)


func _draw_cooldown(c: Vector2, r: float) -> void:
	if cooldown > 0.0:
		# Der dunkle Ausschnitt schrumpft im Uhrzeigersinn, bis der Zauber bereit ist.
		var points := PackedVector2Array([c])
		var steps := maxi(int(32 * cooldown), 1)
		for i in steps + 1:
			points.append(c + Vector2.from_angle(-PI / 2.0 - TAU * cooldown * i / steps) * r)
		if cooldown >= 0.995:
			draw_circle(c, r, COOLDOWN_SHADE)
		else:
			draw_colored_polygon(points, COOLDOWN_SHADE)
	if alert:
		var at := (size / 2.0 + Vector2(0.72, -0.72) * size.x / 2.0).round()
		draw_circle(at, 6.0, Color("2a0f14"))
		draw_circle(at, 5.0, ALERT_COLOR)
		draw_rect(Rect2(at + Vector2(-1, -3), Vector2(2, 4)), Color.WHITE)
		draw_rect(Rect2(at + Vector2(-1, 2), Vector2(2, 1)), Color.WHITE)
	if badge != "":
		var font := get_theme_font(&"font", &"Label")
		var at := Vector2(0, c.y + 4)
		draw_string_outline(font, at, badge, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, 3, Color(0.05, 0.03, 0.08))
		draw_string(font, at, badge, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, Color.WHITE)
