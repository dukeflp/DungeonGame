class_name ItemInfo
extends VBoxContainer
## Zeigt ein Schwert, einen Schild oder einen Zauber mit seinen Werten.
## Mit `compare_to` (was man gerade benutzt) wird verglichen:
## grüner Pfeil = besser, roter Pfeil = schlechter.
## Wird in der Kisten-Karte, in der Tasche, beim Händler und beim Zaubermeister benutzt.

const ARROW_UP := preload("res://assets/ui/arrow_up.png")
const ARROW_DOWN := preload("res://assets/ui/arrow_down.png")
const GOOD := Color("7be36b")
const BAD := Color("ff6b6b")
const MIXED := Color("ffd166")
const DIM := Color("a8a0b8")
const TEXT := Color("f4f0ff")
const MAX_ROWS := 5

## Das Bild doppelt so groß zeigen (für die Kisten-Karte).
@export var big_icon := false

var _icon: TextureRect
var _name: Label
var _rarity: Label
var _description: Label
var _caption: Label
var _verdict: Label
## Pro Zeile: [Name, Zeilen-Kasten, Wert, Pfeil, Differenz]
var _rows := []
var _used_rows := 0
var _pros: Array[String] = []
var _cons: Array[String] = []


func _init() -> void:
	add_theme_constant_override(&"separation", 2)

	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	add_child(head)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(16, 22)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(_icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	_name = _label(TEXT)
	names.add_child(_name)
	_rarity = _label(DIM)
	names.add_child(_rarity)

	_description = _label(DIM)
	add_child(_description)
	_caption = _label(DIM)
	add_child(_caption)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 0)
	add_child(grid)
	for i in MAX_ROWS:
		var name_label := _label(DIM)
		name_label.custom_minimum_size.x = 52
		grid.add_child(name_label)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 3)
		var value := _label(TEXT)
		row.add_child(value)
		var arrow := TextureRect.new()
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		arrow.custom_minimum_size = Vector2(7, 0)
		row.add_child(arrow)
		var amount := _label(TEXT)
		row.add_child(amount)
		grid.add_child(row)
		_rows.append([name_label, row, value, arrow, amount])

	_verdict = _label(TEXT)
	_verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_verdict.custom_minimum_size.x = 150
	add_child(_verdict)


## Zeigt `item`. Ist `compare_to` etwas anderes, gibt es Pfeile und ein Urteil.
## `caption` ersetzt die Zeile „Verglichen mit …“.
func show_item(item: ItemData, compare_to: ItemData, caption := "") -> void:
	_start(item.texture, item.title(), item.rarity_name(), item.rarity_color(), item.description)
	var compare := compare_to != null and compare_to != item
	if caption != "":
		_set_caption(caption)
	elif compare:
		_set_caption("Verglichen mit: %s" % compare_to.title())
	if item is WeaponData:
		_weapon_rows(item, compare_to as WeaponData if compare else null)
	elif item is ArmorData:
		if compare_to == null:
			_set_caption("Du trägst noch keinen Schild.")
		_armor_rows(item, compare_to as ArmorData if compare else null)

	if compare:
		_show_verdict()
	elif compare_to == item:
		_set_verdict("Hast du gerade in der Hand." if item is WeaponData else "Trägst du gerade.", GOOD)
	elif item is ArmorData:
		_set_verdict("Fängt Treffer ab, bevor sie deine Herzen treffen.", GOOD)


## Zeigt einen Zauber. `level` ist die Stufe, die man schon kann (0 = keine).
## Gezeigt werden die Werte der nächsten Stufe.
func show_spell(spell: SpellData, level: int) -> void:
	var state := "Noch nicht gelernt" if level == 0 else "Stufe %d von %d" % [level, SpellData.MAX_LEVEL]
	_start(spell.icon, spell.display_name, state, spell.color, spell.description)
	var next := mini(level, SpellData.MAX_LEVEL - 1)  # Stelle in den Listen
	var upgrade := level > 0 and level < SpellData.MAX_LEVEL
	if upgrade:
		_set_caption("Auf Stufe %d:" % (level + 1))
	var now := level - 1
	var unit := " Leben" if spell.kind == SpellData.Kind.HEILUNG else ""
	var power_diff := spell.power[next] - spell.power[now] if upgrade else 0
	_add_row(spell.power_name, str(spell.power[next]) + unit, power_diff, "%+d" % power_diff if upgrade else "")
	if not spell.freeze_times.is_empty():
		var freeze_diff := spell.freeze_times[next] - spell.freeze_times[now] if upgrade else 0.0
		_add_row("Friert ein", _seconds(spell.freeze_times[next]), freeze_diff)
	var wait_diff := spell.cooldowns[now] - spell.cooldowns[next] if upgrade else 0.0
	_add_row("Wartezeit", _seconds(spell.cooldowns[next]), wait_diff)
	if level >= SpellData.MAX_LEVEL:
		_set_verdict("Höchste Stufe erreicht!", GOOD)


## Einfacher Text unter den Werten (z. B. was eine Verzauberung bewirkt).
func set_note(text: String, color := TEXT) -> void:
	_set_verdict(text, color)


# --- Werte -------------------------------------------------------------------

func _weapon_rows(weapon: WeaponData, other: WeaponData) -> void:
	var compare := other != null
	var damage_diff := weapon.total_damage() - other.total_damage() if compare else 0
	_add_row("Schaden", str(weapon.total_damage()), damage_diff, "%+d" % damage_diff if damage_diff != 0 else "")
	_judge(damage_diff, "mehr Schaden", "weniger Schaden")
	var speed_diff := signf(other.cooldown - weapon.cooldown) if compare else 0.0
	_add_row("Tempo", weapon.speed_label(), speed_diff)
	_judge(speed_diff, "schneller", "langsamer")
	var reach_diff := signf(weapon.reach - other.reach) if compare else 0.0
	_add_row("Reichweite", weapon.reach_label(), reach_diff)
	_judge(reach_diff, "mehr Reichweite", "weniger Reichweite")

	var burn_diff := weapon.burn_damage() - other.burn_damage() if compare else 0
	if weapon.burn_damage() > 0:
		_add_row("Feuer", "brennt, %d Schaden" % weapon.burn_damage(), burn_diff)
	var slow_diff := weapon.slow_time() - other.slow_time() if compare else 0.0
	if weapon.slow_time() > 0.0:
		_add_row("Eis", "bremst %s" % _seconds(weapon.slow_time()), slow_diff)
	if weapon.special != WeaponData.Special.NONE:
		var same_power := compare and other.special == weapon.special
		_add_row("Kraft", weapon.special_label(), weapon.special_damage() - other.special_damage() if same_power else 0)
	# Bei vielen Unterschieden reichen die Pfeile, sonst wird die Karte zu lang.
	if _pros.size() + _cons.size() < 3:
		_judge(burn_diff, "mehr Feuer", "weniger Feuer")
		_judge(slow_diff, "mehr Eis", "weniger Eis")


func _armor_rows(armor: ArmorData, other: ArmorData) -> void:
	var points := armor.shield_points()
	var diff := points - other.shield_points() if other != null else 0
	_add_row("Schutz", "1 Schild" if points == ArmorData.POINTS_PER_SHIELD else "%s Schilde" % _shields(points), diff,
		("+" if diff > 0 else "-") + _shields(absi(diff)) if diff != 0 else "")
	_judge(diff, "mehr Schutz", "weniger Schutz")
	var wait_diff := other.recharge_delay() - armor.recharge_delay() if other != null else 0.0
	_add_row("Lädt auf", "nach %s" % _seconds(armor.recharge_delay()), wait_diff)
	_judge(wait_diff, "lädt früher", "lädt später")


func _judge(diff: float, pro: String, con: String) -> void:
	if diff > 0.0:
		_pros.append(pro)
	elif diff < 0.0:
		_cons.append(con)


# --- Aufbau ------------------------------------------------------------------

func _start(icon: Texture2D, title: String, subtitle: String, color: Color, description: String) -> void:
	_icon.texture = icon
	if big_icon and icon != null:
		# Genau doppelt so groß, damit die Pixel gleichmäßig bleiben.
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_SCALE
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_icon.custom_minimum_size = icon.get_size() * 2.0
	_name.text = title
	_name.add_theme_color_override(&"font_color", color)
	_rarity.text = subtitle
	_rarity.add_theme_color_override(&"font_color", color.darkened(0.2))
	_description.text = description
	_description.visible = description != ""
	_set_caption("")
	_set_verdict("", TEXT)
	_used_rows = 0
	_pros.clear()
	_cons.clear()
	for row: Array in _rows:
		row[0].visible = false
		row[1].visible = false


func _set_caption(text: String) -> void:
	_caption.text = text
	_caption.visible = text != ""


func _set_verdict(text: String, color: Color) -> void:
	_verdict.text = text
	_verdict.visible = text != ""
	_verdict.add_theme_color_override(&"font_color", color)


func _add_row(stat: String, value_text: String, diff: float, amount_text := "") -> void:
	if _used_rows >= MAX_ROWS:
		return
	var row: Array = _rows[_used_rows]
	_used_rows += 1
	row[0].visible = true
	row[1].visible = true
	row[0].text = stat
	var value: Label = row[2]
	var arrow: TextureRect = row[3]
	var amount: Label = row[4]
	value.text = value_text
	var color := TEXT
	if diff > 0.0:
		color = GOOD
		arrow.texture = ARROW_UP
	elif diff < 0.0:
		color = BAD
		arrow.texture = ARROW_DOWN
	else:
		arrow.texture = null
	value.add_theme_color_override(&"font_color", color)
	amount.text = amount_text
	amount.add_theme_color_override(&"font_color", color)


func _show_verdict() -> void:
	if _pros.is_empty() and _cons.is_empty():
		_set_verdict("Gleich gut.", DIM)
	elif _cons.is_empty():
		_set_verdict("Besser: %s!" % _join(_pros), GOOD)
	elif _pros.is_empty():
		_set_verdict("Schwächer: %s." % _join(_cons), BAD)
	else:
		_set_verdict("%s, aber %s." % [_capitalize(_join(_pros)), _join(_cons)], MIXED)


static func _label(color: Color, text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	return label


## Sekunden mit deutschem Komma, ohne überflüssige Null: „4 s“, „3,5 s“.
static func _seconds(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return "%d s" % int(roundf(value))
	return ("%.1f s" % value).replace(".", ",")


## Schildpunkte als Symbole: 12 → „3“, 14 → „3,5“.
static func _shields(points: int) -> String:
	var whole := points / ArmorData.POINTS_PER_SHIELD
	return str(whole) if points % ArmorData.POINTS_PER_SHIELD == 0 else "%d,5" % whole


static func _join(parts: Array[String]) -> String:
	if parts.size() == 1:
		return parts[0]
	return ", ".join(PackedStringArray(parts.slice(0, -1))) + " und " + parts[-1]


static func _capitalize(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)
