extends SceneTree
## Erzeugt die Animationen (SpriteFrames) aus den Sprite-Sheets.
##
## Aufruf (einmalig bzw. wenn neue Sheets dazukommen):
##   Godot --headless --path . --script res://tools/generate_sprite_frames.gd
##
## Die Sheets sind so aufgebaut: jede Spalte ist eine Blickrichtung
## (unten, oben, links, rechts), jede Zeile ein Bild der Animation.
## Die Spielfigur hat dazu „…_schraeg.png“ mit den vier schrägen Ansichten
## (siehe tools/make_diagonals.py).

const DIRECTIONS := ["down", "up", "left", "right"]
const DIAGONALS := ["down_left", "down_right", "up_left", "up_right"]


func _initialize() -> void:
	_build_directional("res://assets/characters/hero/hero_frames.tres", Vector2i(32, 32), [
		# Name, Datei, Bilder, Bilder pro Sekunde, Schleife
		["idle", "res://assets/characters/hero/idle.png", 4, 5.0, true],
		["walk", "res://assets/characters/hero/walk.png", 4, 9.0, true],
		["attack", "res://assets/characters/hero/attack.png", 4, 22.0, false],
		["hit", "res://assets/characters/hero/hit.png", 2, 10.0, false],
		["roll", "res://assets/characters/hero/roll.png", 3, 12.0, false],
	], [
		["dead", "res://assets/characters/hero/dead.png", 2, 4.0, false],
	])
	_build_directional("res://assets/monsters/slime/slime_frames.tres", Vector2i(16, 16), [
		["idle", "res://assets/monsters/slime/slime.png", 4, 6.0, true],
	], [])
	_build_directional("res://assets/monsters/bat/bat_frames.tres", Vector2i(16, 16), [
		["idle", "res://assets/monsters/bat/bat.png", 4, 10.0, true],
	], [])
	quit()


func _build_directional(out_path: String, cell: Vector2i, directional: Array, single: Array) -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim: Array in directional:
		var texture: Texture2D = load(anim[1])
		for d in DIRECTIONS.size():
			var anim_name := StringName("%s_%s" % [anim[0], DIRECTIONS[d]])
			_add_animation(frames, anim_name, texture, cell, d, anim[2], anim[3], anim[4])
		var diagonal_path: String = str(anim[1]).replace(".png", "_schraeg.png")
		if ResourceLoader.exists(diagonal_path):
			var diagonal: Texture2D = load(diagonal_path)
			for d in DIAGONALS.size():
				var anim_name := StringName("%s_%s" % [anim[0], DIAGONALS[d]])
				_add_animation(frames, anim_name, diagonal, cell, d, anim[2], anim[3], anim[4])
	for anim: Array in single:
		var texture: Texture2D = load(anim[1])
		_add_animation(frames, StringName(anim[0]), texture, cell, 0, anim[2], anim[3], anim[4])
	var err := ResourceSaver.save(frames, out_path)
	print("%s -> %s (%d Animationen)" % [out_path, error_string(err), frames.get_animation_names().size()])


func _add_animation(frames: SpriteFrames, anim_name: StringName, texture: Texture2D, cell: Vector2i,
		column: int, count: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for row in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(column * cell.x, row * cell.y, cell.x, cell.y)
		frames.add_frame(anim_name, atlas)
