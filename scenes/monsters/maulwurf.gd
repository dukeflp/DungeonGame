extends Monster
## Maulwurf: wühlt sich unter der Erde heran. Man sieht nur den wandernden Hügel
## und kann ihm nichts tun. Ein Kreis zeigt, wo er hervorbricht. Danach schaut er
## sich kurz verdutzt um: Das ist der Moment zum Zuschlagen.

const MOUND := preload("res://assets/monsters/maulwurf/erdhuegel.png")
const DIG_SOUND := preload("res://assets/sounds/graben.wav")
const EARTH := Color("b07a4a")
## So weit kann er beim Ausholen noch unter der Erde rutschen.
const DASH := 56.0

var underground := true

var _spot := Vector2.ZERO
var _mound := Sprite2D.new()
var _dirt := CPUParticles2D.new()


func _ready() -> void:
	_mound.texture = MOUND
	_mound.position = Vector2(0, -3)
	add_child(_mound)
	_dirt.amount = 8
	_dirt.lifetime = 0.45
	_dirt.local_coords = false
	_dirt.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dirt.emission_rect_extents = Vector2(5, 1)
	_dirt.direction = Vector2.UP
	_dirt.spread = 50.0
	_dirt.gravity = Vector2(0, 120)
	_dirt.initial_velocity_min = 14.0
	_dirt.initial_velocity_max = 34.0
	_dirt.scale_amount_min = 1.0
	_dirt.scale_amount_max = 2.0
	_dirt.color = EARTH
	_dirt.emitting = false
	add_child(_dirt)
	super()
	_dive(true)


func is_targetable() -> bool:
	return super() and not underground


func _dive(down: bool) -> void:
	if underground != down and is_inside_tree():
		OneShotFx.spawn(get_parent(), position + Vector2(0, -5), preload("res://assets/fx/smoke.png"), 6, 0.35).modulate = EARTH.lightened(0.3)
	underground = down
	collision_layer = 0 if down else 4
	_sprite.visible = not down
	$Shadow.visible = not down
	_mound.visible = down
	if down:
		_health_bar.visible = false


func _enter(new_state: State) -> void:
	super(new_state)
	match new_state:
		State.WINDUP:
			var to := _player.global_position - global_position
			_spot = position + to.limit_length(DASH)
			_blast = GroundBlast.spawn(self, _spot, slam_radius, windup_time, contact_damage, EARTH)
			_blast.sound = SLAM_SOUND
			_blast.dusty = true
			_level.play_sound(DIG_SOUND, -2.0)
		State.RECOVER:
			_dive(false)
		State.HURT, State.LUNGE:
			pass
		_:
			_dive(true)


func _think(delta: float) -> void:
	match _state:
		State.WINDUP:
			_move_towards(_spot, 170.0)
			if global_position.distance_to(_spot) < 4.0:
				velocity = Vector2.ZERO
			if _state_time >= windup_time:
				_blast = null
				_enter(State.RECOVER)
		State.RECOVER:
			velocity = Vector2.ZERO
			if _state_time >= recover_time:
				_enter(State.CHASE)
		_:
			super(delta)


func take_hit(damage: int, from_direction: Vector2, color := Color("ffeb8c")) -> void:
	if not underground:
		super(damage, from_direction, color)


func apply_burn(total: int) -> void:
	if not underground:
		super(total)


func apply_slow(time: float) -> void:
	if not underground:
		super(time)


func apply_freeze(time: float) -> void:
	if not underground:
		super(time)


func _update_visuals(delta: float) -> void:
	super(delta)
	_dirt.emitting = underground and velocity.length() > 5.0
	if underground:
		_health_bar.visible = false
		_mound.position = Vector2(0, -3) + Vector2(0, -absf(sin(_move_time * 9.0)) * 1.5 if velocity.length() > 5.0 else 0.0).round()
