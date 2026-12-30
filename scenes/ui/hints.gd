class_name Hints
extends Label
## Tipps für Einsteiger. Jeder erscheint nur einmal pro Handy (siehe Settings):
## die ersten beiden gleich zu Beginn, die anderen dann, wenn sie passen.

const SHOW_TIME := 7.0

var player: Player

var _current := ""
## Davor stand man, als der Tipp erschien.
var _target: Node = null
var _left := 0.0
var _check := 0.0
var _start := Vector2.INF
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -105.0
	offset_right = 105.0
	offset_top = -52.0
	offset_bottom = -16.0
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override(&"font_color", Color("fff2c2"))
	add_theme_color_override(&"font_outline_color", Color(0.1, 0.06, 0.12, 0.9))
	add_theme_constant_override(&"outline_size", 4)
	modulate.a = 0.0


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _start == Vector2.INF:
		_start = player.position
	if _current != "":
		_left -= delta
		if _is_done(_current) or _left <= 0.0:
			_finish()
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.3
		var next := _find()
		if next != "":
			_show(next)


## Welcher Tipp passt gerade? Leer, wenn keiner.
func _find() -> String:
	if not player.is_alive():
		return ""
	if _is_new("laufen"):
		return "laufen"
	if _is_new("schlagen"):
		return "schlagen"
	var target := player.interact_target()
	if target != null:
		match target.get(&"interact_icon"):
			TouchButton.Icon.CHEST:
				if _is_new("kiste"):
					return "kiste"
			TouchButton.Icon.TALK:
				if _is_new("reden"):
					return "reden"
			TouchButton.Icon.REST:
				if _is_new("feuer"):
					return "feuer"
	if _is_new("zauber") and not GameState.spells.is_empty():
		return "zauber"
	if _is_new("karte") and GameState.play_time > 40.0 and not player.in_combat():
		return "karte"
	if _is_new("wissen") and GameState.spells.is_empty() and GameState.wissen >= 6 and not player.in_combat():
		return "wissen"
	return ""


func _text(hint: String) -> String:
	match hint:
		"laufen":
			return "Links tippen und ziehen, um zu laufen."
		"schlagen":
			return "Großer Knopf rechts: mit dem Schwert zuschlagen."
		"kiste":
			return "Der große Knopf zeigt eine Kiste: Tippe ihn an, um sie zu öffnen."
		"reden":
			return "Der große Knopf zeigt eine Sprechblase: Tippe ihn an, um zu reden."
		"feuer":
			return "Ausruhen heilt dich und speichert. Dafür kommen die Monster zurück."
		"zauber":
			return "Deine Zauber liegen auf den kleinen Knöpfen rechts."
		"karte":
			return "Unter der Tasche liegt deine Karte. Dort siehst du, wo es noch hingeht."
		"wissen":
			return "Genug Wissen gesammelt! Im Lager links lehrt dich der Zaubermeister einen Zauber."
	return ""


## Wer es schon gemacht hat, braucht den Tipp nicht mehr.
func _is_done(hint: String) -> bool:
	match hint:
		"laufen":
			return player.position.distance_to(_start) > 24.0
		"schlagen":
			return player.is_attacking()
		"kiste", "reden", "feuer":
			return player.interact_target() != _target
	return false


func _is_new(hint: String) -> bool:
	return not Settings.seen_hints.has(hint)


func _show(hint: String) -> void:
	_current = hint
	_target = player.interact_target()
	# Die Tipps zur Steuerung bleiben, bis man es ausprobiert hat.
	_left = 60.0 if hint in ["laufen", "schlagen"] else SHOW_TIME
	text = _text(hint)
	_blend(1.0)


func _finish() -> void:
	Settings.mark_hint(_current)
	_current = ""
	_check = 1.0
	_blend(0.0)


func _blend(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, 0.3)
