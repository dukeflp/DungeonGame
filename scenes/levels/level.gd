class_name Level
extends Node2D
## Grundlage für alle Orte im Spiel (Wiese und Höhlen): stellt die Figur an die
## richtige Stelle, begrenzt die Kamera, zählt die Monster, speichert beim
## Ausruhen und regelt, was beim Tod passiert.
##
## Jedes Level braucht: „Bodendeko“ (Effekte auf dem Boden), „Entities“ mit
## „Player“ darin und „HUD“.

const TILE := 16.0
const TITLE_SCREEN := "res://scenes/ui/title_screen.tscn"
const GAME_OVER_SOUND := preload("res://assets/sounds/game_over.wav")
const ALL_CLEARED_SOUND := preload("res://assets/sounds/all_cleared.wav")
const ENDING := "res://scenes/ui/ending.tscn"
## Sind alle Könige besiegt, kommt beim Verlassen der Höhle einmal der Abspann.
const BOSSES := ["boss:Tropfsteinhoehle", "boss:Gluthoehle", "boss:Raeuberkeller"]
const ENDING_FLAG := "abspann:Raeuberkeller"
const GOLD := Color("ffcf4a")

## Wird beim Betreten groß eingeblendet.
@export var title := ""
@export var subtitle := ""
## Musik in diesem Level (Namen siehe core/music.gd).
@export var music := &""
## Blätter, Wolken, Funken oder Wassertropfen in der Luft.
@export var ambience := Ambience.Kind.NONE
## So heißt der Ort, an dem man draußen herauskommt (für das Hauptmenü).
@export var exit_place := "Wiese"

## Monster werden pro Gebiet gezählt: Gebiet → [besiegt, alle].
var _tally := {}
## Dieses Gebiet zeigt der Zähler gerade.
var _tally_shown := &""
var _air: Ambience = null
var _freezes := 0

@onready var _player: Player = $Entities/Player
@onready var _entities: Node2D = $Entities
@onready var _hud := $HUD
## Hierhin gehören Effekte, die flach auf dem Boden liegen.
@onready var ground_fx: Node2D = $Bodendeko


func _ready() -> void:
	_place_player()
	_on_placed()
	_limit_camera(_area())
	_hud.bind_player(_player)
	_player.died.connect(_on_player_died)
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		var group := monster_group(monster)
		_tally.get_or_add(group, [0, 0])[1] += 1
		monster.died.connect(_on_monster_died.bind(group))
	show_tally(&"")
	_hud.set_keys(GameState.key_count(name))
	if place_name() != "" and not _hud.has_message():
		_hud.show_banner(place_name(), place_subtitle())
	Music.play(area_music())
	set_air(ambience)


func _process(delta: float) -> void:
	if _player.is_alive():
		GameState.play_time += delta


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## Die Figur steht jetzt dort, wo sie hingehört. (Die Oberwelt schaut hier nach,
## in welchem Gebiet das ist.)
func _on_placed() -> void:
	pass


## Name des Ortes, an dem die Figur gerade ist.
func place_name() -> String:
	return title


func place_subtitle() -> String:
	return subtitle


## Zu welchem Gebiet ein Monster zählt. Höhlen haben nur eins.
func monster_group(_monster: Monster) -> StringName:
	return &""


func show_tally(group: StringName) -> void:
	_tally_shown = group
	var count: Array = _tally.get(group, [0, 0])
	_hud.set_monster_count(count[0], count[1])


## Wechselt, was in der Luft liegt. Das alte verschwindet langsam.
func set_air(kind: Ambience.Kind, seconds := 0.0) -> void:
	if _air != null:
		var old := _air
		var fade_out := create_tween()
		fade_out.tween_property(old, "strength", 0.0, seconds)
		fade_out.tween_callback(old.queue_free)
		_air = null
	if kind == Ambience.Kind.NONE:
		return
	_air = Ambience.new()
	_air.name = "Luft"
	_air.kind = kind
	_air.strength = 0.0 if seconds > 0.0 else 1.0
	add_child(_air)
	if seconds > 0.0:
		create_tween().tween_property(_air, "strength", 1.0, seconds)


## Welche Musik gerade passt. Die Wiese hat im Lager eine eigene.
func area_music() -> StringName:
	return music


## So groß ist das Level in Pixeln.
func _area() -> Rect2:
	return Rect2()


## Eingänge und Lagerfeuer (Gruppe „spawn“) melden sich mit ihrem Namen.
## Die Figur erscheint bei dem, der im Spielstand steht.
func _place_player() -> void:
	if GameState.spawn == "":
		return
	for node in get_tree().get_nodes_in_group(&"spawn"):
		if node.call(&"spawn_id") == GameState.spawn:
			_player.position = node.call(&"spawn_position")
			_player.facing = node.get(&"spawn_facing")
			return


## Die Kamera soll nicht über den Kartenrand hinausschauen.
func _limit_camera(area: Rect2) -> void:
	var camera: Camera2D = _player.get_node("Camera2D")
	camera.limit_left = int(area.position.x)
	camera.limit_top = int(area.position.y)
	camera.limit_right = int(area.end.x)
	camera.limit_bottom = int(area.end.y)


## Wohin ein Monster als Nächstes laufen soll, um nach `to` zu kommen.
## Auf der Wiese einfach geradeaus, sonst um Ecken und Wasser herum.
func route(_from: Vector2, to: Vector2, _flying: bool) -> Vector2:
	return to


## true, wo ein Monster stehen kann.
func is_free(_at: Vector2, _flying := false) -> bool:
	return true


## true, wo Fels ist (nur in Höhlen).
func is_rock(_at: Vector2) -> bool:
	return false


## Sperrt ein Feld für die Wegsuche oder gibt es frei (nur in Höhlen).
func set_blocked(_at: Vector2, _blocked: bool) -> void:
	pass


# --- Speichern und Ortswechsel -------------------------------------------------

## Am Lagerfeuer ausruhen: speichern, dann den Ort neu laden. Damit sind die
## Herzen wieder voll, und die Monster sind zurück. Kisten bleiben offen.
func rest(campfire: Node) -> void:
	GameState.level_path = scene_file_path
	GameState.place = place_name()
	GameState.spawn = campfire.call(&"spawn_id")
	GameState.save_checkpoint()
	GameState.pending_notice = "Ausgeruht und gespeichert! Die Monster sind zurück."
	_hud.change_level(GameState.level_path)


## In ein anderes Level gehen. Dabei wird automatisch gespeichert.
func travel(target_level: String, target_spawn: String) -> void:
	if not _player.is_alive():
		return
	GameState.level_path = target_level
	GameState.place = exit_place if target_level == GameState.START_LEVEL else str(GameState.LEVELS.get(target_level, ""))
	GameState.spawn = target_spawn
	var show_ending := BOSSES.all(GameState.has_flag) and not GameState.has_flag(ENDING_FLAG)
	if show_ending:
		GameState.set_flag(ENDING_FLAG)
	GameState.save_checkpoint()
	# Herzen und Schild bleiben, wie sie sind. Voll werden sie nur am Lagerfeuer.
	GameState.carry_health = _player.health
	GameState.carry_shield = _player.shield
	_hud.change_level(ENDING if show_ending else target_level)


func _on_monster_died(_monster: Monster, group: StringName) -> void:
	var count: Array = _tally[group]
	count[0] += 1
	GameState.kills += 1
	if group == _tally_shown:
		show_tally(group)
	if count[0] == count[1]:
		_hud.show_toast("Alle Monster besiegt!", GOLD)
		play_sound(ALL_CLEARED_SOUND)


func _on_player_died() -> void:
	var ultra := GameState.mode == GameState.Mode.ULTRA
	GameState.deaths += 1
	Music.stop(0.6)
	_hud.show_defeat(ultra)
	play_sound(GAME_OVER_SOUND)
	if ultra:
		# Sofort löschen, nicht erst nach der Pause. Sonst könnte man die App
		# schnell schließen und hätte seinen Spielstand noch.
		GameState.delete_save(GameState.Mode.ULTRA)
	await get_tree().create_timer(3.6 if ultra else 2.6).timeout
	if ultra:
		GameState.new_game()
		_hud.change_level(TITLE_SCREEN)
	else:
		GameState.load_checkpoint()
		_hud.change_level(GameState.level_path)


func play_sound(stream: AudioStream, volume := -6.0) -> void:
	var player := AudioStreamPlayer.new()
	player.bus = &"Effekte"
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


## Hält das Spiel ganz kurz an (oder macht es langsamer). So fühlt sich ein
## harter Treffer schwer an. `seconds` ist echte Zeit.
func freeze(seconds: float, speed := 0.05) -> void:
	_freezes += 1
	Engine.time_scale = minf(Engine.time_scale, speed)
	await get_tree().create_timer(seconds, true, false, true).timeout
	_freezes -= 1
	if _freezes == 0:
		Engine.time_scale = 1.0
