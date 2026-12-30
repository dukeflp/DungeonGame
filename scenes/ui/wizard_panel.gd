class_name WizardPanel
extends ServicePanel
## Das Fenster beim Zaubermeister: Zauber lernen und verbessern, Schwerter und
## Schilde verzaubern. Bezahlt wird mit Wissen.

const SPELLS := 0
const ENCHANT := 1

var _element := WeaponData.Element.FEUER
var _element_buttons := {}


func _init() -> void:
	title = "Zaubermeister"
	face = preload("res://assets/characters/npc/zaubermeister_gesicht.png")
	tab_names = ["Zauber", "Verzaubern"]
	currency_icon = preload("res://assets/items/wissen.png")
	currency_color = WISSEN_COLOR
	voice = preload("res://assets/sounds/voice_zaubermeister.wav")


func _ready() -> void:
	super()
	_add_sound(&"learn", preload("res://assets/sounds/learn.wav"), -6.0)
	_add_sound(&"enchant", preload("res://assets/sounds/enchant.wav"), -6.0)
	for element: WeaponData.Element in [WeaponData.Element.FEUER, WeaponData.Element.EIS]:
		var button := _button("Feuer" if element == WeaponData.Element.FEUER else "Eis")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose_element.bind(element))
		_choice_row.add_child(button)
		_element_buttons[element] = button
	GameState.items_changed.connect(refresh)
	GameState.spells_changed.connect(refresh)
	GameState.wissen_changed.connect(func(_amount: int) -> void: refresh())


func _greeting() -> String:
	if GameState.spells.is_empty():
		return "Aha, ein Lehrling! Bring mir Wissen, und ich lehre dich zaubern."
	return "Na, schon fleißig geübt?"


func _money_amount() -> int:
	return GameState.wissen


func _entries() -> Array:
	return GameState.SPELLS if _tab == SPELLS else GameState.items


func _setup_slot(slot: InventorySlot, entry: Resource, is_selected: bool) -> void:
	if entry is SpellData:
		slot.setup_spell(entry, GameState.spell_level(entry), is_selected)
	else:
		slot.setup(entry as ItemData, is_selected, GameState.is_in_use(entry as ItemData))


func _on_tab_changed() -> void:
	if _tab == SPELLS:
		say("Welchen Zauber möchtest du lernen?")
	else:
		say("Was soll ich verzaubern? Feuer brennt, Eis bremst.")


func _show_details(entry: Resource) -> void:
	if entry is SpellData:
		var spell := entry as SpellData
		var level := GameState.spell_level(spell)
		_info.show_spell(spell, level)
		if level >= SpellData.MAX_LEVEL:
			set_action("Gemeistert", false)
		else:
			set_price_action("Lernen" if level == 0 else "Verbessern", spell.costs[level], "Wissen")
		return

	var item := entry as ItemData
	if not item.can_enchant():
		_info.show_item(item, item)
		_info.set_note("Mehr Magie passt nicht hinein.", ItemInfo.GOOD)
		set_action("Voll verzaubert", false)
		return
	var choose := item is WeaponData and (item as WeaponData).element == WeaponData.Element.NONE
	_choice_row.visible = choose
	for element: WeaponData.Element in _element_buttons:
		mark_button(_element_buttons[element], element == _element)
	_info.show_item(GameState.enchant_preview(item, _element), item, "Nach dem Verzaubern:")
	_info.set_note("")
	set_price_action("Verzaubern", item.enchant_cost(), "Wissen")


func _do_action(entry: Resource) -> void:
	if entry is SpellData:
		var spell := entry as SpellData
		if GameState.learn_spell(spell):
			play(&"learn")
			if GameState.spell_level(spell) == 1:
				say("%s gelernt! Der Zauber liegt jetzt rechts auf einem Knopf." % spell.display_name)
			else:
				say("%s ist jetzt Stufe %d!" % [spell.display_name, GameState.spell_level(spell)])
	elif GameState.enchant(entry as ItemData, _element):
		play(&"enchant")
		say("Hokuspokus! Schau, wie es leuchtet: %s" % (entry as ItemData).title())


func _choose_element(element: WeaponData.Element) -> void:
	_element = element
	play(&"select")
	refresh()
