extends CanvasLayer
## Bildschirmanzeige: Herzen, Schilde, Wissen, Münzen, Monsterzähler, Meldungen,
## Joystick und Knöpfe. Dazu alle Fenster: Tasche, Kisten-Karte, Händler,
## Zaubermeister, Schmied, Weltkarte und Pause-Menü. Solange ein Fenster offen ist, ruht das Spiel.

const HEART_TEXTURE := preload("res://assets/ui/heart.png")
const SHIELD_TEXTURE := preload("res://assets/ui/shield.png")
const REST_SOUND := preload("res://assets/sounds/rest.wav")
const DANGER_SHADER := preload("res://assets/shaders/danger.gdshader")
const HEART_SIZE := 16
## Ab so wenig Lebenspunkten pulsiert der Bildschirmrand rot (ein Herz).
const DANGER_HEALTH := 4
## Vertauscht Rot und Grün: Vergiftete Herzen sind giftgrün.
const POISON_SHADER := "shader_type canvas_item; void fragment() { COLOR.rgb = COLOR.grb; }"
## So viele Lebenspunkte stecken in einem Herz (das Bild hat Viertel-Stufen).
const POINTS_PER_HEART := 4

var _heart_frames: Array[AtlasTexture] = []
var _shield_frames: Array[AtlasTexture] = []
var _player: Player
var _refresh_left := 0.0
var _toast_tween: Tween
var _menus_locked := false
var _leaving := false
var _last_wissen := -1
var _last_coins := -1
var _wissen_pitch := 1.0
var _wissen_combo_left := 0.0
var _boss: Boss = null
var _boss_shown := 0.0
var _banner_tween: Tween
## Roter Bildschirmrand bei Treffern und wenig Leben.
var _danger: ColorRect
var _danger_time := 0.0
var _hurt_flash := 0.0
var _last_health := -1
var _hints: Hints

@onready var _hearts: HBoxContainer = $Root/Life/Hearts
@onready var _shields: HBoxContainer = $Root/Life/Shields
@onready var _coin_icon: TextureRect = $Root/CoinRow/Icon
@onready var _coin_label: Label = $Root/CoinRow/Label
@onready var _coin_sound: AudioStreamPlayer = $CoinSound
@onready var _monster_label: Label = $Root/MonsterLabel
@onready var _key_row: HBoxContainer = $Root/KeyRow
@onready var _key_label: Label = $Root/KeyRow/Label
@onready var _boss_bar: Control = $Root/BossBar
@onready var _boss_name: Label = $Root/BossBar/Name
@onready var _boss_fill: ColorRect = $Root/BossBar/Fill
@onready var _boss_lag: ColorRect = $Root/BossBar/Lag
@onready var _banner: Control = $Root/Banner
@onready var _wissen_icon: TextureRect = $Root/WissenRow/Icon
@onready var _wissen_label: Label = $Root/WissenRow/Label
@onready var _wissen_sound: AudioStreamPlayer = $WissenSound
@onready var _info: Label = $Root/InfoLabel
@onready var _toast: Label = $Root/Toast
@onready var _defeat: Control = $Root/Defeat
@onready var _attack_button: TouchButton = $Root/AttackButton
@onready var _bag_button: TouchButton = $Root/BagButton
@onready var _menu_button: TouchButton = $Root/MenuButton
@onready var _map_button: TouchButton = $Root/MapButton
@onready var _spell_buttons: Array[TouchButton] = [$Root/SpellButton1, $Root/SpellButton2, $Root/SpellButton3]
@onready var _merchant: MerchantPanel = $Root/MerchantPanel
@onready var _wizard: WizardPanel = $Root/WizardPanel
@onready var _smith: SmithPanel = $Root/SmithPanel
@onready var _map: MapPanel = $Root/MapPanel
@onready var _pause_menu: PauseMenu = $Root/PauseMenu
@onready var _fade: ColorRect = $Root/Fade
@onready var _loot_card: LootCard = $Root/LootCard
@onready var _inventory: InventoryPanel = $Root/InventoryPanel


func _ready() -> void:
	_heart_frames = _cut_frames(HEART_TEXTURE)
	_shield_frames = _cut_frames(SHIELD_TEXTURE)
	_toast.visible = false
	_defeat.visible = false
	_banner.visible = false
	_boss_bar.visible = false

	_danger = ColorRect.new()
	_danger.material = ShaderMaterial.new()
	(_danger.material as ShaderMaterial).shader = DANGER_SHADER
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.visible = false
	$Root.add_child(_danger)
	$Root.move_child(_danger, 0)
	_danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hints = Hints.new()
	$Root.add_child(_hints)
	$Root.move_child(_hints, _toast.get_index())

	_bag_button.pressed.connect(open_inventory)
	_loot_card.closed.connect(_resume)
	_inventory.closed.connect(_resume)
	_menu_button.pressed.connect(open_pause_menu)
	_merchant.closed.connect(_resume)
	_wizard.closed.connect(_resume)
	_smith.closed.connect(_resume)
	_map_button.pressed.connect(open_map)
	_map.closed.connect(_resume)
	_map_button.alert = GameState.map_news
	_pause_menu.closed.connect(_resume)
	_pause_menu.reload_requested.connect(_on_reload_requested)
	_pause_menu.restart_requested.connect(_on_restart_requested)
	_pause_menu.main_menu_requested.connect(_on_main_menu_requested)
	GameState.notice.connect(show_toast)
	GameState.item_found.connect(_on_item_found)
	GameState.wissen_changed.connect(_on_wissen_changed)
	_on_wissen_changed(GameState.wissen)
	GameState.keys_changed.connect(set_keys)
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)
	GameState.spells_changed.connect(_update_spell_buttons)
	_update_spell_buttons()

	# Aus Schwarz einblenden
	_fade.visible = true
	_fade.modulate.a = 1.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade, "modulate:a", 0.0, 0.35)
	tween.tween_callback(_fade.hide)
	if GameState.pending_notice != "":
		show_toast(GameState.pending_notice, Color("ffd98a"))
		GameState.pending_notice = ""
		var sound := AudioStreamPlayer.new()
		sound.bus = &"Effekte"
		sound.stream = REST_SOUND
		sound.volume_db = -8.0
		add_child(sound)
		sound.play()
		sound.finished.connect(sound.queue_free)


## Verbindet die Anzeige mit der Figur (Herzen, Schilde, Zauber, Aktionsknopf).
func bind_player(player: Player) -> void:
	_player = player
	set_health(player.health, player.max_health)
	set_shield(player.shield, player.max_shield)
	player.health_changed.connect(set_health)
	player.shield_changed.connect(set_shield)
	var poisoned := ShaderMaterial.new()
	poisoned.shader = Shader.new()
	poisoned.shader.code = POISON_SHADER
	player.poison_changed.connect(func(active: bool) -> void:
		for heart: CanvasItem in _hearts.get_children():
			heart.use_parent_material = true
		_hearts.material = poisoned if active else null)
	player.interact_target_changed.connect(_on_interact_target_changed)
	_hints.player = player


func _process(delta: float) -> void:
	if _player != null:
		for i in _spell_buttons.size():
			var left := _player.spell_cooldown_left(i + 1)
			_spell_buttons[i].cooldown = _player.spell_cooldown_ratio(i + 1)
			_spell_buttons[i].badge = str(ceili(left)) if left > 0.0 else ""
	_update_boss_bar(delta)
	_update_danger(delta)
	_wissen_combo_left = maxf(_wissen_combo_left - delta, 0.0)
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = 0.5
		_info.text = "v%s  %d FPS%s" % [
			ProjectSettings.get_setting("application/config/version"),
			Engine.get_frames_per_second(),
			"  Ultra-hart" if GameState.mode == GameState.Mode.ULTRA else "",
		]


func _unhandled_input(event: InputEvent) -> void:
	# Am PC öffnet „I“ die Tasche.
	if event.is_action_pressed(&"inventory"):
		open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map"):
		open_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		open_pause_menu()
		get_viewport().set_input_as_handled()


func set_health(current: int, maximum: int) -> void:
	_fill_row(_hearts, _heart_frames, current, maximum)
	if _last_health >= 0 and current < _last_health:
		_hurt_flash = 1.0
		# Die Herzen zucken kurz.
		_hearts.pivot_offset = _hearts.size / 2.0
		_hearts.scale = Vector2(1.15, 1.3)
		create_tween().tween_property(_hearts, "scale", Vector2.ONE, 0.2)
	_last_health = current


func _update_danger(delta: float) -> void:
	_hurt_flash = maxf(_hurt_flash - delta * 3.5, 0.0)
	var strength := _hurt_flash * 0.9
	if _last_health > 0 and _last_health <= DANGER_HEALTH:
		_danger_time += delta
		strength = maxf(strength, 0.42 + 0.2 * sin(_danger_time * 5.0))
	_danger.visible = strength > 0.0
	if _danger.visible:
		(_danger.material as ShaderMaterial).set_shader_parameter(&"strength", strength)


func set_shield(current: int, maximum: int) -> void:
	_fill_row(_shields, _shield_frames, current, maximum)


## Bildstreifen mit fünf Stufen zerlegen: leer, ¼, ½, ¾, voll.
static func _cut_frames(strip: Texture2D) -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	for i in POINTS_PER_HEART + 1:
		var frame := AtlasTexture.new()
		frame.atlas = strip
		frame.region = Rect2(i * HEART_SIZE, 0, HEART_SIZE, HEART_SIZE)
		frames.append(frame)
	return frames


static func _fill_row(row: HBoxContainer, frames: Array[AtlasTexture], current: int, maximum: int) -> void:
	var count := ceili(float(maximum) / POINTS_PER_HEART)
	while row.get_child_count() < count:
		var symbol := TextureRect.new()
		symbol.stretch_mode = TextureRect.STRETCH_KEEP
		row.add_child(symbol)
	for i in row.get_child_count():
		var symbol: TextureRect = row.get_child(i)
		symbol.visible = i < count
		symbol.texture = frames[clampi(current - i * POINTS_PER_HEART, 0, POINTS_PER_HEART)]


func set_monster_count(defeated: int, total: int) -> void:
	_monster_label.text = "Monster: %d / %d" % [defeated, total]


## Schlüssel dieser Höhle. Ohne Schlüssel ist die Zeile weg.
func set_keys(amount: int) -> void:
	_key_row.visible = amount > 0
	_key_label.text = "Schlüssel: %d" % amount


## true, solange eine Meldung zu lesen ist.
func has_message() -> bool:
	return _toast.visible


func has_banner() -> bool:
	return _banner.visible


## Große Schrift in der Mitte: Name einer Höhle oder eines Endgegners.
func show_banner(text: String, small := "") -> void:
	$Root/Banner/Title.text = text
	$Root/Banner/Subtitle.text = small
	_banner.visible = true
	_banner.modulate.a = 0.0
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.35)
	_banner_tween.tween_interval(1.7)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)
	_banner_tween.tween_callback(_banner.hide)


## Große Lebensleiste für einen Endgegner.
func show_boss(boss: Boss) -> void:
	_boss = boss
	_boss_shown = 0.0
	_boss_name.text = boss.display_name
	_boss_bar.visible = true
	# Viele Herzen und Schilde brauchen Platz: Dann rückt die Leiste nach rechts.
	var symbols: int = [_hearts, _shields].reduce(func(sum: int, row: HBoxContainer) -> int:
		return sum + row.get_children().filter(func(c: Control) -> bool: return c.visible).size(), 0)
	_boss_bar.position.x = maxf(_boss_bar.position.x, 4.0 + symbols * (HEART_SIZE + 1) + 14.0)


func _update_boss_bar(delta: float) -> void:
	if not _boss_bar.visible:
		return
	var ratio := 0.0
	if _boss != null and is_instance_valid(_boss):
		ratio = clampf(float(_boss.health) / _boss.max_health, 0.0, 1.0)
		_boss_fill.color = Color("ff5a3c") if _boss.enraged else Color("d8404f")
	else:
		_boss_bar.visible = false
	var full: float = $Root/BossBar/Back.size.x - 2.0
	# Beim Auftritt füllt sich die Leiste, danach zeigt sie das Leben.
	_boss_shown = minf(_boss_shown + delta, 1.0)
	_boss_fill.size.x = roundf(full * minf(ratio, _boss_shown))
	# Der helle Streifen dahinter zeigt, wie viel der letzte Treffer gebracht hat.
	_boss_lag.size.x = maxf(_boss_fill.size.x, move_toward(_boss_lag.size.x, _boss_fill.size.x, 40.0 * delta))


## Der Aktionsknopf zeigt statt des Schwerts, was man gerade tun kann:
## Truhe öffnen, reden oder am Feuer ausruhen.
func _on_interact_target_changed(target: Node) -> void:
	var icon: Variant = target.get(&"interact_icon") if target != null else null
	_attack_button.icon = icon if icon != null else TouchButton.Icon.SWORD


## Gelernte Zauber erscheinen mit ihrem Bild auf den Zauber-Knöpfen.
func _update_spell_buttons() -> void:
	for i in _spell_buttons.size():
		var spell := GameState.spell_in_slot(i + 1)
		var learned := spell != null and GameState.spell_level(spell) > 0
		_spell_buttons[i].enabled = learned
		_spell_buttons[i].texture = spell.icon if learned else null


## Kurze Meldung in der Bildschirmmitte oben.
func show_toast(text: String, color: Color = Color.WHITE) -> void:
	_toast.text = text
	_toast.add_theme_color_override(&"font_color", color)
	_toast.visible = true
	_toast.modulate.a = 1.0
	# Der dunkle Hintergrund soll genau so breit sein wie der Text.
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_toast.position.y = 36.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_toast.hide)


func show_defeat(all_lost := false) -> void:
	if all_lost:
		$Root/Defeat/Subtitle.text = "Ultra-hart: Alles ist verloren.\nSpielzeit %s, besiegte Monster: %d" % [
			GameState.play_time_text(), GameState.kills,
		]
		$Root/Defeat/Subtitle.position.y += 10.0
	# Nach dem Tod keine Fenster mehr öffnen (gleich geht es neu los).
	_menus_locked = true
	_bag_button.enabled = false
	_menu_button.enabled = false
	_map_button.enabled = false
	_defeat.visible = true
	_defeat.modulate.a = 0.0
	create_tween().tween_property(_defeat, "modulate:a", 1.0, 0.8)


func open_inventory() -> void:
	if _menus_locked or get_tree().paused:
		return
	get_tree().paused = true
	_inventory.open()


func open_pause_menu() -> void:
	if _menus_locked or get_tree().paused:
		return
	get_tree().paused = true
	_pause_menu.open()


func open_map() -> void:
	if _menus_locked or get_tree().paused:
		return
	get_tree().paused = true
	_map_button.alert = false
	Settings.mark_hint("karte")
	_map.open(_player)


## Ein neues Gebiet steht auf der Karte.
func announce_map() -> void:
	GameState.map_news = true
	point_to_map("Neues Gebiet auf deiner Karte!")


## Der Kartenknopf macht auf sich aufmerksam.
func point_to_map(text: String) -> void:
	_map_button.alert = true
	_map_button.pivot_offset = _map_button.size / 2.0
	var tween := create_tween().set_loops(4)
	tween.tween_property(_map_button, "scale", Vector2(1.25, 1.25), 0.25)
	tween.tween_property(_map_button, "scale", Vector2.ONE, 0.35)
	show_toast(text, Color("ffd98a"))


## Wird von den Figuren im Lager und im Dorf aufgerufen (Gruppe „hud“).
func open_service(service: Npc.Service) -> void:
	if _menus_locked or get_tree().paused:
		return
	get_tree().paused = true
	match service:
		Npc.Service.HAENDLER:
			_merchant.open()
		Npc.Service.ZAUBERMEISTER:
			_wizard.open()
		Npc.Service.SCHMIED:
			_smith.open()


func _on_item_found(item: ItemData) -> void:
	if _menus_locked:
		return
	get_tree().paused = true
	_loot_card.open(item)


func _on_reload_requested() -> void:
	GameState.load_checkpoint()
	change_level(GameState.level_path)


func _on_restart_requested() -> void:
	GameState.new_game(GameState.mode)
	change_level(GameState.level_path)


func _on_main_menu_requested() -> void:
	change_level("res://scenes/ui/title_screen.tscn")


## Blendet nach Schwarz ab und lädt dann das Level (auch dasselbe noch einmal).
func change_level(path: String) -> void:
	if _leaving:
		return
	_leaving = true
	_menus_locked = true
	get_tree().paused = true
	_fade.visible = true
	_fade.modulate.a = 0.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade, "modulate:a", 1.0, 0.3)
	await tween.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


func _resume() -> void:
	get_tree().paused = false


func _on_wissen_changed(amount: int) -> void:
	_wissen_label.text = "Wissen: %d" % amount
	if _last_wissen >= 0 and amount > _last_wissen:
		# Mehrere Kugeln kurz hintereinander: der Ton steigt jedes Mal ein bisschen.
		_wissen_pitch = minf(_wissen_pitch + 0.07, 1.7) if _wissen_combo_left > 0.0 else 1.0
		_wissen_combo_left = 0.6
		_wissen_sound.pitch_scale = _wissen_pitch
		_wissen_sound.play()
		_wissen_icon.pivot_offset = _wissen_icon.size / 2.0
		_wissen_icon.scale = Vector2(1.6, 1.6)
		create_tween().tween_property(_wissen_icon, "scale", Vector2.ONE, 0.15)
	_last_wissen = amount


func _on_coins_changed(amount: int) -> void:
	_coin_label.text = "Münzen: %d" % amount
	# Beim Händler klingt es schon, hier nur für aufgesammelte Münzen.
	if _last_coins >= 0 and amount > _last_coins and not get_tree().paused:
		_coin_sound.pitch_scale = randf_range(0.95, 1.1)
		_coin_sound.play()
		_coin_icon.pivot_offset = _coin_icon.size / 2.0
		_coin_icon.scale = Vector2(1.6, 1.6)
		create_tween().tween_property(_coin_icon, "scale", Vector2.ONE, 0.15)
	_last_coins = amount
