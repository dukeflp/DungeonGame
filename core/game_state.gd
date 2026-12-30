extends Node
## Der Spielstand: Tasche, angelegtes Schwert und Schild, Wissen, Münzen,
## gelernte Zauber, Schlüssel, geöffnete Kisten und besiegte Endgegner.
## Ist als Autoload „GameState“ überall erreichbar.
##
## Gespeichert wird am Lagerfeuer und beim Betreten oder Verlassen einer Höhle.
## - Spielmodus „Normal“: Beim Tod geht es zurück auf diesen Stand.
## - Spielmodus „Ultra-hart“: Beim Tod wird der Spielstand gelöscht.
## Jeder Modus hat seine eigene Datei. So kann ein Tod in „Ultra-hart“ nie den
## Spielstand aus „Normal“ mitreißen.

signal items_changed
signal equipped_changed(weapon: WeaponData)
signal armor_changed(armor: ArmorData)
## Etwas wurde gefunden (z. B. in einer Kiste) und liegt jetzt in der Tasche.
signal item_found(item: ItemData)
signal wissen_changed(amount: int)
signal coins_changed(amount: int)
signal spells_changed
signal hearts_changed(hearts: int)
signal keys_changed(amount: int)
## Kurze Meldung für die Bildschirmanzeige.
signal notice(text: String, color: Color)

enum Mode { NORMAL, ULTRA }

const MODE_NAMES := ["Normal", "Ultra-hart"]
const START_LEVEL := "res://scenes/levels/test_field.tscn"
## Alle Orte im Spiel mit ihrem Namen (für das Hauptmenü). Nur diese werden geladen.
const LEVELS := {
	START_LEVEL: "Wiese",
	"res://scenes/levels/tropfsteinhoehle.tscn": "Tropfsteinhöhle",
	"res://scenes/levels/gluthoehle.tscn": "Gluthöhle",
	"res://scenes/levels/raeuberkeller.tscn": "Räuberkeller",
}
const START_HEARTS := 3
const MAX_HEARTS := 6
const START_WEAPON := preload("res://data/weapons/kurzschwert.tres")
const SPELLS: Array[SpellData] = [
	preload("res://data/spells/feuerball.tres"),
	preload("res://data/spells/frostwelle.tres"),
	preload("res://data/spells/heilung.tres"),
]
## So viele Dinge passen in die Tasche.
const BAG_SIZE := 12
const SAVE_VERSION := 1

## Hier liegt der Spielstand. (Automatische Tests nehmen einen anderen Ort.)
## „Ultra-hart“ bekommt daneben eine eigene Datei, siehe _path().
var save_path := "user://spielstand.json"

var mode := Mode.NORMAL
## Wo die Figur gerade ist und wo sie dort erscheint (Eingang oder Lagerfeuer).
var level_path := START_LEVEL
## Name des Ortes fürs Hauptmenü, z. B. „Verlassenes Dorf“. Leer = aus LEVELS.
var place := ""
var spawn := ""

var items: Array[ItemData] = []
var equipped: WeaponData
## Der angelegte Schild, null = keiner.
var armor: ArmorData
var wissen := 0
var coins := 0
## Gelernte Zauber: id → Stufe (1 bis 3).
var spells := {}
## Schon geöffnete Kisten (bleiben nach dem Neuladen offen).
var opened_chests := {}
## Was sonst für immer erledigt ist: besiegte Endgegner, offene Türen, Geheimgänge.
var flags := {}
## Schlüssel in der Tasche: Name der Höhle → Anzahl.
var keys := {}
## So viele Herzen hat die Figur höchstens. Herzkristalle geben eins dazu.
var hearts := START_HEARTS
## Lebens- und Schildpunkte beim Wechsel in ein anderes Level, -1 = voll.
var carry_health := -1
var carry_shield := -1
## Statistik für den Abspann: Spielzeit in Sekunden, besiegte Monster, eigene Tode.
var play_time := 0.0
var kills := 0
var deaths := 0
## Meldung, die nach dem nächsten Laden des Levels erscheint.
var pending_notice := ""
## Auf der Karte gibt es etwas Neues, das noch nicht angeschaut wurde.
var map_news := false

var _checkpoint := {}


func _ready() -> void:
	new_game()


func new_game(new_mode := Mode.NORMAL) -> void:
	mode = new_mode
	level_path = START_LEVEL
	place = ""
	spawn = ""
	flags = {}
	keys = {}
	hearts = START_HEARTS
	carry_health = -1
	carry_shield = -1
	var first := make_item(START_WEAPON) as WeaponData
	items.assign([first])
	equipped = first
	armor = null
	wissen = 0
	coins = 0
	spells = {}
	opened_chests = {}
	play_time = 0.0
	kills = 0
	deaths = 0
	pending_notice = ""
	map_news = false
	_checkpoint = _to_dict()
	_emit_all()


# --- Tasche ------------------------------------------------------------------

## Jedes Stück ist ein eigenes Exemplar, damit man es einzeln verzaubern kann.
static func make_item(template: ItemData) -> ItemData:
	var item: ItemData = template.duplicate()
	if template.resource_path != "":
		item.source_path = template.resource_path
	return item


func is_bag_full() -> bool:
	return items.size() >= BAG_SIZE


func is_in_use(item: ItemData) -> bool:
	return item != null and (item == equipped or item == armor)


## Das angelegte Gegenstück zum Vergleichen: Schwert zu Schwert, Schild zu Schild.
func counterpart(item: ItemData) -> ItemData:
	return armor if item is ArmorData else equipped


## Legt etwas Gefundenes in die Tasche. Gibt false zurück, wenn sie voll ist.
func add_item(found: ItemData) -> bool:
	if is_bag_full():
		return false
	var item := make_item(found)
	items.append(item)
	items_changed.emit()
	item_found.emit(item)
	return true


func equip(item: ItemData) -> void:
	if is_in_use(item) or not items.has(item):
		return
	if item is WeaponData:
		equipped = item
		equipped_changed.emit(equipped)
	elif item is ArmorData:
		armor = item
		armor_changed.emit(armor)
	items_changed.emit()


## Wirft etwas weg. Was man gerade benutzt, kann man nicht wegwerfen.
func discard(item: ItemData) -> bool:
	if is_in_use(item) or not items.has(item):
		return false
	items.erase(item)
	items_changed.emit()
	return true


# --- Höhlen: Schlüssel, Türen, Endgegner, Herzen -----------------------------

func has_flag(flag: String) -> bool:
	return flag == "" or flags.has(flag)


func set_flag(flag: String) -> void:
	flags[flag] = true


func key_count(level_name: String) -> int:
	return int(keys.get(level_name, 0))


func add_key(level_name: String, amount := 1) -> void:
	keys[level_name] = key_count(level_name) + amount
	keys_changed.emit(key_count(level_name))


func use_key(level_name: String) -> bool:
	if key_count(level_name) <= 0:
		return false
	add_key(level_name, -1)
	return true


## Ein Herzkristall: für immer ein Herz mehr.
func add_heart() -> void:
	hearts = mini(hearts + 1, MAX_HEARTS)
	hearts_changed.emit(hearts)


# --- Händler -----------------------------------------------------------------

func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	add_coins(-amount)
	return true


## Kauft ein Stück. Gibt das neue Exemplar zurück oder null, wenn es nicht geht.
func buy(template: ItemData) -> ItemData:
	if is_bag_full() or not spend_coins(template.price):
		return null
	var item := make_item(template)
	items.append(item)
	items_changed.emit()
	return item


func sell(item: ItemData) -> bool:
	var value := item.sell_price()
	if not discard(item):
		return false
	add_coins(value)
	return true


# --- Zaubermeister -----------------------------------------------------------

func add_wissen(amount: int) -> void:
	wissen += amount
	wissen_changed.emit(wissen)


func spend_wissen(amount: int) -> bool:
	if wissen < amount:
		return false
	add_wissen(-amount)
	return true


func spell_level(spell: SpellData) -> int:
	return spells.get(spell.id, 0)


func spell_in_slot(slot: int) -> SpellData:
	for spell in SPELLS:
		if spell.slot == slot:
			return spell
	return null


## Lernt einen Zauber oder hebt ihn eine Stufe an.
func learn_spell(spell: SpellData) -> bool:
	var level := spell_level(spell)
	if level >= SpellData.MAX_LEVEL or not spend_wissen(spell.costs[level]):
		return false
	spells[spell.id] = level + 1
	spells_changed.emit()
	return true


## Verzaubert ein Stück eine Stufe höher. Bei Schwertern legt die erste
## Verzauberung fest, ob es ein Feuer- oder ein Eisschwert wird.
func enchant(item: ItemData, element := WeaponData.Element.NONE) -> bool:
	if not items.has(item) or not item.can_enchant() or not spend_wissen(item.enchant_cost()):
		return false
	_apply_enchant(item, element)
	items_changed.emit()
	if item == armor:
		armor_changed.emit(armor)
	elif item == equipped:
		equipped_changed.emit(equipped)
	return true


## So sähe das Stück nach der Verzauberung aus (zum Vergleichen).
func enchant_preview(item: ItemData, element := WeaponData.Element.NONE) -> ItemData:
	var copy: ItemData = item.duplicate()
	_apply_enchant(copy, element)
	return copy


# --- Schmied -------------------------------------------------------------------

## Schärft eine Waffe oder verstärkt einen Schild um eine Stufe.
func forge(item: ItemData, price: int) -> bool:
	if not items.has(item) or not item.can_forge() or not spend_coins(price):
		return false
	item.forge_level += 1
	items_changed.emit()
	if item == armor:
		armor_changed.emit(armor)
	elif item == equipped:
		equipped_changed.emit(equipped)
	return true


## So sähe das Stück nach dem Schmieden aus (zum Vergleichen).
func forge_preview(item: ItemData) -> ItemData:
	var copy: ItemData = item.duplicate()
	copy.forge_level += 1
	return copy


static func _apply_enchant(item: ItemData, element: WeaponData.Element) -> void:
	item.enchant_level += 1
	if item is WeaponData and (item as WeaponData).element == WeaponData.Element.NONE:
		(item as WeaponData).element = element


# --- Speichern ---------------------------------------------------------------

## Speichern: im Speicher und als Datei.
func save_checkpoint() -> void:
	_checkpoint = _to_dict()
	_write()


func _write() -> void:
	var file := FileAccess.open(_path(mode), FileAccess.WRITE)
	if file == null:
		push_warning("Spielstand konnte nicht geschrieben werden: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(_checkpoint, "\t"))


## Setzt alles auf den letzten Speicherpunkt zurück. Nur die Statistik läuft weiter.
func load_checkpoint() -> void:
	_checkpoint["stats"] = _stats()
	_from_dict(_checkpoint)
	if has_save(mode):
		_write()


func _stats() -> Dictionary:
	return {"time": play_time, "kills": kills, "deaths": deaths}


## Spielzeit zum Anzeigen, z. B. „12:05“ oder „1:02:05“.
func play_time_text() -> String:
	var seconds := int(play_time)
	if seconds >= 3600:
		return "%d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]
	return "%d:%02d" % [seconds / 60, seconds % 60]


func has_save(which: Mode) -> bool:
	return not _read_save(which).is_empty()


func has_any_save() -> bool:
	return has_save(Mode.NORMAL) or has_save(Mode.ULTRA)


## Name des Ortes, an dem dieser Spielstand weitergeht (für das Hauptmenü).
func save_place(which: Mode) -> String:
	var data := _read_save(which)
	var known := str(data.get("place", ""))
	return known if known != "" else str(LEVELS[_known_level(str(data.get("level", "")))])


## Lädt den Spielstand vom Gerät. Gibt false zurück, wenn es keinen gibt.
func load_save(which := Mode.NORMAL) -> bool:
	var data := _read_save(which)
	if data.is_empty():
		return false
	mode = which
	_from_dict(data)
	_checkpoint = _to_dict()
	return true


func delete_save(which := Mode.NORMAL) -> void:
	if FileAccess.file_exists(_path(which)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(which)))


func _path(which: Mode) -> String:
	return save_path if which == Mode.NORMAL else save_path.get_basename() + "_ultra.json"


func _read_save(which: Mode) -> Dictionary:
	if not FileAccess.file_exists(_path(which)):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(which)))
	if parsed is Dictionary and int(parsed.get("version", 0)) == SAVE_VERSION:
		return parsed
	return {}


func _known_level(path: String) -> String:
	return path if LEVELS.has(path) else START_LEVEL


func _to_dict() -> Dictionary:
	var list := []
	for item in items:
		list.append({
			"path": item.source_path,
			"level": item.enchant_level,
			"element": (item as WeaponData).element if item is WeaponData else 0,
			"forge": item.forge_level,
		})
	return {
		"version": SAVE_VERSION,
		"items": list,
		"weapon": items.find(equipped),
		"armor": items.find(armor),
		"wissen": wissen,
		"coins": coins,
		"spells": spells.duplicate(),
		"chests": opened_chests.keys(),
		"level": level_path,
		"place": place,
		"spawn": spawn,
		"flags": flags.keys(),
		"keys": keys.duplicate(),
		"hearts": hearts,
		"stats": _stats(),
	}


func _from_dict(data: Dictionary) -> void:
	items.clear()
	for entry: Dictionary in data.get("items", []):
		# Nur eigene Dateien laden. Gibt es ein Stück nicht mehr, fällt es weg –
		# der Platz bleibt erst einmal frei, damit die Nummern unten noch stimmen.
		var path := str(entry.get("path", ""))
		var template: ItemData = null
		if path.begins_with("res://data/") and ResourceLoader.exists(path):
			template = load(path) as ItemData
		if template == null:
			items.append(null)
			continue
		var item := make_item(template)
		item.enchant_level = clampi(int(entry.get("level", 0)), 0, ItemData.MAX_ENCHANT)
		item.forge_level = clampi(int(entry.get("forge", 0)), 0, ItemData.MAX_FORGE)  # seit Version 0.8
		if item is WeaponData:
			(item as WeaponData).element = clampi(int(entry.get("element", 0)), 0, 2) as WeaponData.Element
		items.append(item)
	equipped = _item_at(int(data.get("weapon", 0))) as WeaponData
	armor = _item_at(int(data.get("armor", -1))) as ArmorData
	items.assign(items.filter(func(i: ItemData) -> bool: return i != null))
	if equipped == null:
		equipped = make_item(START_WEAPON) as WeaponData
		items.push_front(equipped)
	wissen = int(data.get("wissen", 0))
	coins = int(data.get("coins", 0))
	spells = {}
	var saved_spells: Dictionary = data.get("spells", {})
	for id: Variant in saved_spells:
		spells[StringName(str(id))] = clampi(int(saved_spells[id]), 1, SpellData.MAX_LEVEL)
	opened_chests = {}
	for key: Variant in data.get("chests", []):
		opened_chests[str(key)] = true
	# Alles ab hier gibt es erst seit Version 0.6, ältere Spielstände haben es nicht.
	level_path = _known_level(str(data.get("level", "")))
	spawn = str(data.get("spawn", ""))
	place = str(data.get("place", ""))  # seit Version 0.8
	flags = {}
	for flag: Variant in data.get("flags", []):
		flags[str(flag)] = true
	keys = {}
	var saved_keys: Dictionary = data.get("keys", {})
	for level_name: Variant in saved_keys:
		keys[str(level_name)] = maxi(int(saved_keys[level_name]), 0)
	hearts = clampi(int(data.get("hearts", START_HEARTS)), START_HEARTS, MAX_HEARTS)
	# Seit Version 0.7
	var stats: Dictionary = data.get("stats", {})
	play_time = maxf(float(stats.get("time", 0.0)), 0.0)
	kills = maxi(int(stats.get("kills", 0)), 0)
	deaths = maxi(int(stats.get("deaths", 0)), 0)
	carry_health = -1
	carry_shield = -1
	_emit_all()


func _item_at(index: int) -> ItemData:
	return items[index] if index >= 0 and index < items.size() else null


func _emit_all() -> void:
	items_changed.emit()
	equipped_changed.emit(equipped)
	armor_changed.emit(armor)
	wissen_changed.emit(wissen)
	coins_changed.emit(coins)
	spells_changed.emit()
	hearts_changed.emit(hearts)
