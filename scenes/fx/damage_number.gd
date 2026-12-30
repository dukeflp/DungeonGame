extends Node2D
## Schadenszahl, die über einem getroffenen Monster aufploppt und verblasst.
## Die Farbe zeigt die Seltenheit des Schwerts, große Treffer erscheinen doppelt so groß.

var text := "1"
var color := Color("ffeb8c")
var big := false


func _ready() -> void:
	var label: Label = $Label
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	if big:
		label.add_theme_font_size_override(&"font_size", 18)
		label.offset_left = -24.0
		label.offset_right = 24.0
		label.offset_top = -12.0
		label.offset_bottom = 12.0

	scale = Vector2(1.5, 1.5)
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", position.y - (14.0 if big else 10.0), 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(0.35 if big else 0.3)
	tween.chain().tween_callback(queue_free)
