extends Npc
## Der Schmied im verlassenen Dorf. Die Waschbären halten ihn in einem Käfig
## fest. Sind die Wachen besiegt, kann man ihn befreien. Danach schärft er Waffen
## und verstärkt Schilde, das erste Stück umsonst.

const FREE_FLAG := "schmied:frei"
const GUARDS := &"schmied_wache"
const CLANK := preload("res://assets/sounds/aufprall.wav")
const FREE_SOUND := preload("res://assets/sounds/geheimnis.wav")

var _free := false
var _called := false
## Hämmert ab und zu, solange niemand zusieht.
var _hammer := 2.0


func _ready() -> void:
	super()
	_free = GameState.has_flag(FREE_FLAG)
	$Kaefig.visible = not _free


func _guards() -> int:
	return get_tree().get_nodes_in_group(GUARDS).filter(func(m: Monster) -> bool: return m.health > 0).size()


func interact(player: Player) -> void:
	if _free:
		super(player)
		return
	if _guards() > 0:
		GameState.notice.emit("Hol mich hier raus! Aber erst die Waschbären!", Color("ffb066"))
		return
	_free = true
	GameState.set_flag(FREE_FLAG)
	var level := get_tree().get_first_node_in_group(&"level") as Level
	level.play_sound(CLANK, -6.0)
	level.play_sound(FREE_SOUND)
	var tween := create_tween().set_parallel()
	tween.tween_property($Kaefig, "position:y", $Kaefig.position.y - 34.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property($Kaefig, "modulate:a", 0.0, 0.25).set_delay(0.4)
	get_tree().call_group(&"hud", &"show_banner", "Der Schmied ist frei!", "Dein erstes Stück schärft er umsonst.")


func _process(delta: float) -> void:
	super(delta)
	if not _free and not _called and _guards() == 0:
		_called = true
		GameState.notice.emit("Die Wachen sind weg. Befreie den Schmied!", Color("ffd75e"))
	_bubble.visible = _bubble.visible or not _free
