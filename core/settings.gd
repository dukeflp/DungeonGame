extends Node
## Einstellungen des Geräts: Lautstärken, Vibration und welche Tipps man schon
## gesehen hat. Sie gelten für alle Spielstände und haben eine eigene Datei.
## Ist als Autoload „Settings“ überall erreichbar.

signal changed

const STEPS := 10
const SECTION := "einstellungen"

## Hier liegen die Einstellungen. (Automatische Tests nehmen einen anderen Ort.)
var file_path := "user://einstellungen.cfg"

## Lautstärken von 0 (aus) bis 10.
var music_volume := 7:
	set(value):
		music_volume = clampi(value, 0, STEPS)
		_changed()
var sound_volume := 10:
	set(value):
		sound_volume = clampi(value, 0, STEPS)
		_changed()
var vibration := true:
	set(value):
		vibration = value
		_changed()
## Tipps für Einsteiger erscheinen nur beim ersten Mal.
var seen_hints := {}

var _loading := false


func _ready() -> void:
	load_file()


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(file_path) == OK:
		_loading = true
		music_volume = int(file.get_value(SECTION, "musik", music_volume))
		sound_volume = int(file.get_value(SECTION, "effekte", sound_volume))
		vibration = bool(file.get_value(SECTION, "vibration", vibration))
		seen_hints = {}
		for hint: String in PackedStringArray(file.get_value(SECTION, "tipps", PackedStringArray())):
			seen_hints[hint] = true
		_loading = false
	_changed(false)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "musik", music_volume)
	file.set_value(SECTION, "effekte", sound_volume)
	file.set_value(SECTION, "vibration", vibration)
	file.set_value(SECTION, "tipps", PackedStringArray(seen_hints.keys()))
	var error := file.save(file_path)
	if error != OK:
		push_warning("Einstellungen konnten nicht gespeichert werden: %s" % error_string(error))


func mark_hint(hint: String) -> void:
	seen_hints[hint] = true
	save_file()


## Das Handy kurz vibrieren lassen. `strength` geht von 0 bis 1.
func vibrate(milliseconds: int, strength := 0.5) -> void:
	if vibration:
		Input.vibrate_handheld(milliseconds, strength)


func _changed(save := true) -> void:
	if _loading:
		return
	var bus := AudioServer.get_bus_index(&"Effekte")
	AudioServer.set_bus_mute(bus, sound_volume == 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(sound_volume / float(STEPS), 0.001)))
	changed.emit()
	if save:
		save_file()
