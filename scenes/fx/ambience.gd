class_name Ambience
extends Node2D
## Was in der Luft liegt und dem Ort Leben gibt: Wolkenschatten, Blätter und
## Vögel auf der Wiese, Wassertropfen in der Tropfsteinhöhle, Funken in der
## Gluthöhle, Nebel, Glühwürmchen und Wind im verlassenen Dorf. Folgt der Kamera,
## die Teilchen selbst bleiben in der Welt.

enum Kind { NONE, WIESE, TROPFEN, FUNKEN, DORF }

const LEAF := preload("res://assets/fx/blatt.png")
const CLOUD := preload("res://assets/fx/wolke.png")
const RIPPLE := preload("res://assets/fx/tropfen.png")
const BIRD_SOUND := preload("res://assets/sounds/vogel.wav")
const DROP_SOUND := preload("res://assets/sounds/tropfen.wav")
const BUBBLE_SOUND := preload("res://assets/sounds/blubbern.wav")
const FOG := preload("res://assets/fx/nebel.png")
const WIND_SOUND := preload("res://assets/sounds/wind.ogg")
const CLOUD_COUNT := 4
const CLOUD_SPEED := Vector2(7.0, 2.0)
## Über der Dunkelheit der Höhlen (die liegt auf Ebene 60).
const ABOVE_DARKNESS := 61

var kind := Kind.NONE
## 1 = voll da, 0 = weg. Beim Wechsel in ein anderes Gebiet wird überblendet.
var strength := 1.0:
	set(value):
		strength = value
		modulate.a = value

var _particles: CPUParticles2D
var _clouds: Array[Sprite2D] = []
var _fog: Array[Sprite2D] = []
var _time := 0.0
var _volume := 0.0
var _sound := AudioStreamPlayer.new()
var _sound_wait := 4.0
var _drop_wait := 1.0


func _ready() -> void:
	_sound.bus = &"Effekte"
	add_child(_sound)
	match kind:
		Kind.WIESE:
			_sound.stream = BIRD_SOUND
			_sound.volume_db = -16.0
			_add_clouds()
			_add_leaves()
		Kind.TROPFEN:
			_sound.stream = DROP_SOUND
			_sound.volume_db = -12.0
		Kind.FUNKEN:
			_sound.stream = BUBBLE_SOUND
			_sound.volume_db = -20.0
			_add_sparks()
		Kind.DORF:
			var wind: AudioStreamOggVorbis = WIND_SOUND
			wind.loop = true
			_sound.stream = wind
			_sound.volume_db = -24.0
			_sound.play()
			_add_fog()
			_add_fireflies()
	_volume = _sound.volume_db


func _process(delta: float) -> void:
	_time += delta
	_sound.volume_db = _volume + linear_to_db(maxf(strength, 0.001))
	var view := _view()
	if _particles != null:
		_particles.global_position = view.get_center()
	for cloud in _clouds:
		# Wer links oder rechts hinauszieht, kommt auf der anderen Seite wieder herein.
		var room := view.grow_individual(130.0, 60.0, 130.0, 60.0)
		cloud.position += CLOUD_SPEED * delta
		cloud.position.x = wrapf(cloud.position.x, room.position.x, room.end.x)
		cloud.position.y = wrapf(cloud.position.y, room.position.y, room.end.y)
	if kind == Kind.TROPFEN:
		_drop_wait -= delta
		if _drop_wait <= 0.0:
			_drop_wait = randf_range(0.5, 1.8)
			_drip(view)
		return  # das Geräusch gehört zum Tropfen
	for i in _fog.size():
		# Der Nebel bleibt an der Welt hängen und zieht langsam weiter.
		_fog[i].position = view.position.floor()
		_fog[i].region_rect = Rect2((view.position + Vector2(_time * (5.0 + i * 4.0), i * 70.0)).floor(), view.size + Vector2(2, 2))
	if kind == Kind.DORF:
		return  # der Wind weht die ganze Zeit
	_sound_wait -= delta
	if _sound_wait <= 0.0:
		_sound_wait = randf_range(7.0, 18.0)
		_sound.pitch_scale = randf_range(0.85, 1.25)
		_sound.play()


## Der sichtbare Ausschnitt der Welt.
func _view() -> Rect2:
	var camera := get_viewport().get_camera_2d()
	var center := camera.get_screen_center_position() if camera != null else Vector2.ZERO
	var size := get_viewport_rect().size
	return Rect2(center - size / 2.0, size)


# --- Wiese ---------------------------------------------------------------------

func _add_clouds() -> void:
	var view := _view()
	for i in CLOUD_COUNT:
		var cloud := Sprite2D.new()
		cloud.texture = CLOUD
		cloud.scale = Vector2.ONE * (3 if i % 2 == 0 else 2)
		cloud.modulate = Color(0.04, 0.05, 0.2, 0.11)
		cloud.z_index = 12
		cloud.position = view.position + Vector2(
			view.size.x * (i + randf() * 0.6) / CLOUD_COUNT, view.size.y * randf())
		add_child(cloud)
		_clouds.append(cloud)


func _add_leaves() -> void:
	_particles = _emitter(9, 9.0)
	_particles.texture = LEAF
	var flip := CanvasItemMaterial.new()
	flip.particles_animation = true
	flip.particles_anim_h_frames = 6
	flip.particles_anim_v_frames = 1
	flip.particles_anim_loop = true
	_particles.material = flip
	_particles.anim_speed_min = 4.0
	_particles.anim_speed_max = 7.0
	_particles.anim_offset_max = 1.0
	_particles.direction = Vector2(1.0, 0.55)
	_particles.spread = 14.0
	_particles.initial_velocity_min = 12.0
	_particles.initial_velocity_max = 24.0
	_particles.z_index = 14
	_fade_in_out(Color(1, 1, 1, 0.85))


# --- Verlassenes Dorf ---------------------------------------------------------------

func _add_fog() -> void:
	for i in 2:
		var fog := Sprite2D.new()
		fog.texture = FOG
		fog.centered = false
		fog.region_enabled = true
		fog.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		fog.modulate = Color(0.74, 0.78, 1.0, 0.075 - i * 0.025)
		fog.z_index = ABOVE_DARKNESS
		add_child(fog)
		_fog.append(fog)


func _add_fireflies() -> void:
	_particles = _emitter(26, 5.0)
	_particles.direction = Vector2.RIGHT
	_particles.spread = 180.0
	_particles.initial_velocity_min = 3.0
	_particles.initial_velocity_max = 12.0
	_particles.scale_amount_min = 1.0
	_particles.scale_amount_max = 2.0
	_particles.z_index = ABOVE_DARKNESS
	_fade_in_out(Color(0.86, 1.0, 0.42, 0.95))


# --- Gluthöhle -------------------------------------------------------------------

func _add_sparks() -> void:
	_particles = _emitter(34, 4.5)
	_particles.direction = Vector2.UP
	_particles.spread = 24.0
	_particles.initial_velocity_min = 8.0
	_particles.initial_velocity_max = 26.0
	_particles.scale_amount_min = 1.0
	_particles.scale_amount_max = 2.0
	_particles.z_index = ABOVE_DARKNESS
	_fade_in_out(Color(1.0, 0.62, 0.25, 0.9))


func _emitter(amount: int, seconds: float) -> CPUParticles2D:
	var emitter := CPUParticles2D.new()
	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.preprocess = seconds
	emitter.local_coords = false
	emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emitter.emission_rect_extents = get_viewport_rect().size / 2.0 + Vector2(30, 30)
	emitter.gravity = Vector2.ZERO
	emitter.global_position = _view().get_center()
	add_child(emitter)
	return emitter


func _fade_in_out(color: Color) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), color, color, Color(color, 0.0)])
	_particles.color_ramp = ramp


# --- Tropfsteinhöhle ---------------------------------------------------------------

## Ein Tropfen fällt irgendwo in der Nähe der Figur von der Decke.
func _drip(view: Rect2) -> void:
	var at := (view.get_center() + Vector2(randf_range(-90.0, 90.0), randf_range(-60.0, 60.0))).round()
	var level := get_parent() as Level
	if level.is_rock(at):
		return
	var drop := ColorRect.new()
	drop.color = Color(0.72, 0.88, 1.0, 0.9)
	drop.size = Vector2(1, 4)
	drop.position = at + Vector2(0, -70)
	drop.z_index = 14
	add_child(drop)
	var tween := create_tween()
	tween.tween_property(drop, "position:y", at.y - 4.0, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tween.finished
	drop.queue_free()
	OneShotFx.spawn(level.ground_fx, at, RIPPLE, 3, 0.4)
	_sound.pitch_scale = randf_range(0.8, 1.4)
	_sound.play()
