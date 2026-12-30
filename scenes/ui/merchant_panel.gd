class_name MerchantPanel
extends ServicePanel
## Das Fenster beim Händler: Schwerter und Schilde gegen Münzen kaufen,
## Dinge aus der Tasche verkaufen.

const POTION := preload("res://data/heiltrank.tres")
## Das gibt es zu kaufen (höchstens 8 Dinge).
const STOCK: Array[ItemData] = [
	POTION,
	preload("res://data/armor/holzschild.tres"),
	preload("res://data/armor/eisenschild.tres"),
	preload("res://data/armor/goldschild.tres"),
	preload("res://data/weapons/eisenschwert.tres"),
	preload("res://data/weapons/degen.tres"),
	preload("res://data/weapons/streitaxt.tres"),
]
const BUY := 0
const SELL := 1


func _init() -> void:
	title = "Händler"
	face = preload("res://assets/characters/npc/haendler_gesicht.png")
	tab_names = ["Kaufen", "Verkaufen"]
	currency_icon = preload("res://assets/items/muenze.png")
	currency_color = COIN_COLOR
	voice = preload("res://assets/sounds/voice_haendler.wav")


func _ready() -> void:
	super()
	_add_sound(&"buy", preload("res://assets/sounds/shop_buy.wav"), -6.0)
	_add_sound(&"sell", preload("res://assets/sounds/shop_sell.wav"), -6.0)
	_add_sound(&"heal", preload("res://assets/sounds/heal.wav"), -6.0)
	GameState.items_changed.connect(refresh)
	GameState.coins_changed.connect(func(_amount: int) -> void: refresh())


func _greeting() -> String:
	if GameState.armor == null:
		return "Ohne Schild da raus? Mutig! Schau dich ruhig um."
	return "Willkommen zurück! Was darf es sein?"


func _money_amount() -> int:
	return GameState.coins


func _entries() -> Array:
	return STOCK if _tab == BUY else GameState.items


func _setup_slot(slot: InventorySlot, entry: Resource, is_selected: bool) -> void:
	var item := entry as ItemData
	var too_expensive := _tab == BUY and item.price > GameState.coins
	slot.setup(item, is_selected, GameState.is_in_use(item), too_expensive)


func _on_tab_changed() -> void:
	say("Such dir etwas aus." if _tab == BUY else "Zeig her, was hast du dabei?")


func _show_details(entry: Resource) -> void:
	var item := entry as ItemData
	_info.show_item(item, null if item == POTION else GameState.counterpart(item))
	if _tab == SELL:
		if GameState.is_in_use(item):
			set_action("Benutzt du gerade", false)
		else:
			set_action("Verkaufen: +%d Münzen" % item.sell_price(), true)
	elif item == POTION:
		var player := _player()
		_info.set_note("Trinkst du sofort.", ItemInfo.DIM)
		if player != null and player.health >= player.max_health:
			set_action("Deine Herzen sind voll", false)
		else:
			set_price_action("Kaufen", item.price, "Münzen")
	elif GameState.is_bag_full():
		set_action("Deine Tasche ist voll", false)
	else:
		set_price_action("Kaufen", item.price, "Münzen")


func _do_action(entry: Resource) -> void:
	var item := entry as ItemData
	if _tab == SELL:
		_sell(item)
	elif item == POTION:
		if GameState.spend_coins(POTION.price):
			_player().heal(_player().max_health)
			play(&"heal")
			say("Prost! Jetzt siehst du gleich besser aus.")
			refresh()
	else:
		var bought := GameState.buy(item)
		if bought != null:
			# Gekauftes wird gleich angelegt, das alte Stück bleibt in der Tasche.
			GameState.equip(bought)
			play(&"buy")
			say("Gute Wahl! Ich habe es dir gleich angelegt.")
			refresh()


func _sell(item: ItemData) -> void:
	var precious := item.enchant_level > 0 or item.rarity >= ItemData.Rarity.EPISCH
	if precious and not _confirm:
		_confirm = true
		say("Ein besonderes Stück! Willst du es wirklich hergeben?")
		set_action("Sicher? +%d Münzen" % item.sell_price(), true)
		return
	var value := item.sell_price()
	if GameState.sell(item):
		play(&"sell")
		say("Abgemacht! Hier sind %d Münzen." % value)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player
