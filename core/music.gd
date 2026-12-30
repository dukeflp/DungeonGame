extends Node
## Hintergrundmusik. Blendet weich von einem Stück ins nächste und läuft beim
## Wechsel in ein anderes Level durch. Ist als Autoload „Music“ überall erreichbar.
##
## Die Stücke sind verschieden laut aufgenommen. Die zweite Zahl gleicht das aus,
## damit die Musik immer gleich weit unter den Kampfgeräuschen liegt.

const TRACKS := {
	&"titel": [preload("res://assets/music/titel.ogg"), -14.5],
	&"wiese": [preload("res://assets/music/wiese.ogg"), -6.5],
	&"lager": [preload("res://assets/music/lager.ogg"), -9.0],
	&"tropfstein": [preload("res://assets/music/tropfstein.ogg"), -4.5],
	&"glut": [preload("res://assets/music/glut.ogg"), -14.0],
	&"dorf": [preload("res://assets/music/dorf.ogg"), -6.5],
	&"keller": [preload("res://assets/music/keller.ogg"), -10.0],
	&"kampf": [preload("res://assets/music/kampf.ogg"), -3.0],
	&"endgegner": [preload("res://assets/music/endgegner.ogg"), -5.5],
	&"abspann": [preload("res://assets/music/abspann.ogg"), -10.0],
}
## Diese Stücke gehen dort weiter, wo sie zuletzt aufgehört haben.
const RESUME: Array[StringName] = [&"wiese", &"lager", &"tropfstein", &"glut", &"dorf", &"keller"]
## So viel leiser ist die Musik, solange ein Fenster offen ist.
const DUCKED := 0.5

## Das laufende Stück, leer = Stille.
var current := &""
## In den Einstellungen soll man die echte Lautstärke hören.
var duck_in_menus := true

var _players: Array[AudioStreamPlayer] = []
var _tweens: Array[Tween] = [null, null]
var _active := 0
var _positions := {}
var _duck := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Musik"
		add_child(player)
		_players.append(player)
	for track: StringName in TRACKS:
		(TRACKS[track][0] as AudioStreamOggVorbis).loop = true
	Settings.changed.connect(_apply_volume)
	_apply_volume()


func _process(delta: float) -> void:
	var target := DUCKED if get_tree().paused and duck_in_menus else 1.0
	if _duck != target:
		_duck = move_toward(_duck, target, delta * 2.0)
		_apply_volume()


func _notification(what: int) -> void:
	# App im Hintergrund: keine Musik.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for player in _players:
			player.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED


## Wechselt zu diesem Stück. Läuft es schon, passiert nichts.
func play(track: StringName, fade := 1.2) -> void:
	set_tempo(1.0)
	if track == current:
		return
	if not TRACKS.has(track):
		stop(fade)
		return
	_fade_out(fade)
	current = track
	_active = 1 - _active
	var player := _players[_active]
	var stream: AudioStream = TRACKS[track][0]
	if player.stream != stream or not player.playing:
		player.stream = stream
		player.volume_linear = 0.0
		player.play(float(_positions.get(track, 0.0)))
	player.pitch_scale = 1.0
	_fade(_active, db_to_linear(TRACKS[track][1]), fade)


## Blendet aus bis zur Stille.
func stop(fade := 0.8) -> void:
	_fade_out(fade)
	current = &""


## Schneller, wenn es ernst wird (Endgegner wird wütend). 1 = normal.
func set_tempo(factor: float) -> void:
	if current != &"" and not is_equal_approx(_players[_active].pitch_scale, factor):
		create_tween().tween_property(_players[_active], "pitch_scale", factor, 0.5)


func _fade_out(fade: float) -> void:
	if current == &"":
		return
	var player := _players[_active]
	if current in RESUME:
		_positions[current] = player.get_playback_position()
	_fade(_active, 0.0, fade)
	_tweens[_active].tween_callback(player.stop)


func _fade(index: int, volume: float, seconds: float) -> void:
	if _tweens[index] != null:
		_tweens[index].kill()
	_tweens[index] = create_tween()
	_tweens[index].tween_property(_players[index], "volume_linear", volume, seconds)


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index(&"Musik")
	var volume := Settings.music_volume / float(Settings.STEPS) * _duck
	AudioServer.set_bus_mute(bus, Settings.music_volume == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))
