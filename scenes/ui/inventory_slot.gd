class_name InventorySlot
extends Button
## Ein Feld in der Tasche, beim Händler oder beim Zaubermeister. Zeigt einen
## Gegenstand oder Zauber, umrandet in der Farbe seiner Seltenheit.
## Goldener Rahmen = ausgewählt, grüne Ecke = gerade benutzt, „+1“ = verzaubert,
## helle Punkte links unten = Stufen beim Schmied.

const SLOT_SIZE := Vector2(28, 28)
const OUTLINE := Color("0e0a14")
const EMPTY_FILL := Color("1a1424")
const EMPTY_BORDER := Color("3a3150")
const SELECTED := Color("ffe08a")
const EQUIPPED := Color("7be36b")

var _texture: Texture2D
var _color := Color.WHITE
var _badge := ""
var _forged := 0
var _selected := false
var _equipped := false
var _dimmed := false


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	focus_mode = Control.FOCUS_NONE
	flat = true


## Leeres Feld: `item` = null. `dimmed` = blass (z. B. zu teuer).
func setup(item: ItemData, selected: bool, equipped: bool, dimmed := false) -> void:
	_texture = item.texture if item != null else null
	_color = item.rarity_color() if item != null else Color.WHITE
	_badge = "+%d" % item.enchant_level if item != null and item.enchant_level > 0 else ""
	_forged = item.forge_level if item != null else 0
	_finish(selected, equipped, dimmed)


func setup_spell(spell: SpellData, level: int, selected: bool) -> void:
	_texture = spell.icon
	_color = spell.color
	_badge = str(level) if level > 0 else ""
	_forged = 0
	_finish(selected, false, level == 0)


func _finish(selected: bool, equipped: bool, dimmed: bool) -> void:
	_selected = selected
	_equipped = equipped
	_dimmed = dimmed
	disabled = _texture == null
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var fill := EMPTY_FILL
	var border := EMPTY_BORDER
	if _texture != null:
		fill = EMPTY_FILL.lerp(_color, 0.16)
		border = _color.darkened(0.3)
	draw_rect(r, OUTLINE)
	draw_rect(r.grow(-1), border)
	draw_rect(r.grow(-2), fill)
	if _selected:
		_frame(r, SELECTED)
		_frame(r.grow(-1), SELECTED)
	if _texture != null:
		var tint := Color(1, 1, 1, 0.45) if _dimmed else Color.WHITE
		draw_texture(_texture, ((size - _texture.get_size()) / 2.0).floor(), tint)
	if _equipped:
		draw_colored_polygon(PackedVector2Array([Vector2(2, 2), Vector2(9, 2), Vector2(2, 9)]), EQUIPPED)
	for i in _forged:
		draw_rect(Rect2(3, size.y - 7 - i * 5, 4, 4), OUTLINE)
		draw_rect(Rect2(4, size.y - 6 - i * 5, 2, 2), Color("d8e4f0"))
	if _badge != "":
		var font := get_theme_font(&"font", &"Label")
		var at := Vector2(0, size.y - 4)
		draw_string_outline(font, at, _badge, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 3, 9, 3, OUTLINE)
		draw_string(font, at, _badge, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 3, 9, SELECTED)


## Ein Pixel breiter Rahmen (gefüllte Rechtecke bleiben pixelgenau).
func _frame(r: Rect2, color: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position, Vector2(1, r.size.y)), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), color)
