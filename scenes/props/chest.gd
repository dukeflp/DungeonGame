extends StaticBody2D
## Schatztruhe. Vor die Truhe stellen und den Aktionsknopf drücken.
## Den Inhalt im Inspektor unter „Content“ einstellen (aus data/weapons oder data/armor).
## Er kommt in die Tasche, danach zeigt eine Karte, was er besser kann.
## Unter „Coins“ kann man zusätzlich (oder nur) Münzen hineinlegen, in Höhlen auch
## einen Schlüssel oder einen Herzkristall (ein Herz mehr für immer).

const COIN := preload("res://scenes/pickups/muenze.tscn")
const WISSEN_ORB := preload("res://scenes/pickups/wissen_orb.tscn")
const KEY_TEXTURE := preload("res://assets/items/schluessel.png")
const HEART_TEXTURE := preload("res://assets/items/herzkristall.png")
const KEY_SOUND := preload("res://assets/sounds/schluessel.wav")
const SECRET_SOUND := preload("res://assets/sounds/geheimnis.wav")

@export var content: ItemData
@export var coins := 0
@export var wissen := 0
@export var has_key := false
@export var has_heart := false
## Kleine (grüne) oder große (rote) Truhe.
@export var chest_texture: Texture2D = preload("res://assets/props/chest_small.png"):
	set(value):
		chest_texture = value
		if is_node_ready():
			$Sprite.texture = value

## Leuchtet in dunklen Höhlen (die Kiste nach einem Endgegner).
var light_radius := 0.0

var _opened := false

## Dieses Symbol zeigt der Aktionsknopf, wenn man davor steht.
var interact_icon := TouchButton.Icon.CHEST

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	_sprite.texture = chest_texture
	# Einmal geöffnete Kisten bleiben offen, auch nach dem Speichern und Laden.
	if GameState.opened_chests.has(_key()):
		_opened = true
		_sprite.frame = 1


func _key() -> String:
	return "%s/%s" % [_level().name, name]


func _level() -> Level:
	return get_tree().get_first_node_in_group(&"level") as Level


func can_interact() -> bool:
	return not _opened


func interact(_player: Player) -> void:
	if _opened:
		return
	if content != null and GameState.is_bag_full():
		GameState.notice.emit("Tasche voll! Verkaufe oder wirf etwas weg.", Color("ff8a8a"))
		return
	_opened = true
	GameState.opened_chests[_key()] = true
	_sprite.frame = 1
	$OpenSound.play()
	_spill(COIN, coins)
	_spill(WISSEN_ORB, wissen)
	if coins > 0 and wissen > 0:
		GameState.notice.emit("%d Münzen und %d Wissen!" % [coins, wissen], Color("ffd75e"))
	elif coins > 0:
		GameState.notice.emit("%d Münzen!" % coins, Color("ffd75e"))
	elif wissen > 0:
		GameState.notice.emit("%d Wissen!" % wissen, Color("9ee6ff"))
	if has_key:
		_rise(KEY_TEXTURE, func() -> void:
			GameState.add_key(_level().name)
			_level().play_sound(KEY_SOUND)
			GameState.notice.emit("Ein Schlüssel! Welche Tür er wohl öffnet?", Color("ffd75e")))
	elif has_heart:
		_rise(HEART_TEXTURE, func() -> void:
			GameState.add_heart()
			_level().play_sound(SECRET_SOUND)
			GameState.notice.emit("Herzkristall! Du hast jetzt %d Herzen." % GameState.hearts, Color("ff8a9a")))
	elif content != null:
		_rise(content.texture, GameState.add_item.bind(content))


func _spill(scene: PackedScene, count: int) -> void:
	for i in count:
		var loot: Node2D = scene.instantiate()
		loot.position = position + Vector2(0, 2)
		loot.set(&"launch", Vector2.from_angle(randf_range(0.15, 0.85) * PI) * randf_range(8.0, 24.0))
		get_parent().add_child(loot)


## Der Inhalt steigt aus der Truhe auf, dann bekommt man ihn.
func _rise(texture: Texture2D, action: Callable) -> void:
	var item := Sprite2D.new()
	item.texture = texture
	item.position = Vector2(0, -12)
	item.z_index = 10
	add_child(item)
	var tween := create_tween()
	tween.tween_property(item, "position:y", -28.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(action)
	tween.tween_interval(0.3)
	tween.tween_property(item, "modulate:a", 0.0, 0.3)
	tween.tween_callback(item.queue_free)
