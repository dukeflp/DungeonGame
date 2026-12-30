class_name SmithPanel
extends ServicePanel
## Das Fenster beim Schmied: Waffen schärfen und Schilde verstärken. Bezahlt wird
## mit Münzen, das allererste Stück ist umsonst.

const FIRST_FLAG := "schmied:erstes"
const WEAPONS := 0


func _init() -> void:
	title = "Schmied"
	face = preload("res://assets/characters/npc/schmied_gesicht.png")
	tab_names = ["Waffen", "Schilde"]
	currency_icon = preload("res://assets/items/muenze.png")
	currency_color = COIN_COLOR
	voice = preload("res://assets/sounds/voice_schmied.wav")


func _ready() -> void:
	super()
	_add_sound(&"forge", preload("res://assets/sounds/amboss.wav"), -6.0)
	GameState.items_changed.connect(refresh)
	GameState.coins_changed.connect(func(_amount: int) -> void: refresh())


func open() -> void:
	super()
	_select_worn()
	refresh()


## Das angelegte Stück ist gleich ausgewählt.
func _select_worn() -> void:
	_selected = maxi(_entries().find(GameState.equipped if _tab == WEAPONS else GameState.armor), 0)


func _greeting() -> String:
	if _is_first():
		return "Du hast mich gerettet! Das erste Stück geht aufs Haus."
	return "Was soll heute auf den Amboss?"


func _is_first() -> bool:
	return not GameState.has_flag(FIRST_FLAG)


func _price(item: ItemData) -> int:
	return 0 if _is_first() else item.forge_cost()


func _money_amount() -> int:
	return GameState.coins


func _entries() -> Array:
	return GameState.items.filter(func(item: ItemData) -> bool: return (item is WeaponData) == (_tab == WEAPONS))


func _setup_slot(slot: InventorySlot, entry: Resource, is_selected: bool) -> void:
	slot.setup(entry as ItemData, is_selected, GameState.is_in_use(entry as ItemData))


func _on_tab_changed() -> void:
	_select_worn()
	if _entries().is_empty():
		say("Du hast gar keinen Schild dabei.")
	else:
		say("Schärfer geht immer." if _tab == WEAPONS else "Dickeres Metall hält mehr aus.")


func _show_details(entry: Resource) -> void:
	var item := entry as ItemData
	if not item.can_forge():
		_info.show_item(item, item)
		_info.set_note("Besser bekomme ich das nicht hin.", ItemInfo.GOOD)
		set_action("Meisterstück", false)
		return
	_info.show_item(GameState.forge_preview(item), item, "Nach dem Schmieden:")
	_info.set_note("")
	var verb := "Schärfen" if item is WeaponData else "Verstärken"
	if _is_first():
		set_action("%s: umsonst!" % verb, true)
	else:
		set_price_action(verb, _price(item), "Münzen")


func _do_action(entry: Resource) -> void:
	var item := entry as ItemData
	if not GameState.forge(item, _price(item)):
		return
	GameState.set_flag(FIRST_FLAG)
	play(&"forge")
	say("Kling, klang, fertig! %s" % ("Vorsicht, scharf." if item is WeaponData else "Da kommt so schnell nichts durch."))
	refresh()
