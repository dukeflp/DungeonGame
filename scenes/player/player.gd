class_name Player
extends CharacterBody2D
## Die Spielfigur. Läuft per Joystick (am PC: WASD/Pfeiltasten) und benutzt
## den Aktionsknopf (am PC: Leertaste oder J): Steht eine Kiste oder jemand zum
## Reden vor der Figur, wird sie benutzt, sonst wird mit dem Schwert geschlagen.
## Solange ein Monster hinter der Figur her ist, gibt es immer das Schwert.
##
## Die drei Zauber-Knöpfe (am PC: K, L, O) lösen die gelernten Zauber aus.
##
## Der Ursprung der Figur liegt an den Füßen, damit sie richtig vor oder
## hinter Bäumen und anderen Figuren gezeichnet wird.

signal health_changed(current: int, maximum: int)
signal shield_changed(current: int, maximum: int)
signal died
## Was man gerade benutzen kann (Kiste, Händler …), null = nichts.
signal interact_target_changed(target: Node)
## Vergiftet oder wieder gesund.
signal poison_changed(active: bool)
## Ein Zauber wurde ausgelöst.
signal spell_cast(spell: SpellData)

const HITTABLE_MASK := 4   # Physik-Ebene 3 „Treffbar“
const INTERACT_MASK := 8   # Physik-Ebene 4 „Interaktiv“
## Höhe der Hand über den Füßen (dort sitzt das Schwert).
const HAND_HEIGHT := 6.0
## Von hier aus wird die Reichweite gemessen. Die Monster haben ihre Mitte auf
## derselben Höhe, darum reicht das Schwert in alle Richtungen gleich weit.
const HIT_HEIGHT := 3.0
const KNOCKBACK_SPEED := 160.0
## Ab dieser Wartezeit zählt ein Schwert als schwere Waffe.
const HEAVY_COOLDOWN := 0.4
## So schnell lädt der Schild (Sekunden pro Punkt).
const SHIELD_TICK := 0.3
## So lange nach einem Kampf bleibt der Aktionsknopf noch das Schwert. Sonst würde
## man beim schnellen Tippen direkt nach dem letzten Treffer eine Kiste öffnen.
const COMBAT_COOLDOWN := 0.8
## Feuerbälle suchen sich in diesem Umkreis ein Ziel, das etwa in Blickrichtung liegt.
const AIM_RANGE := 150.0
## Die acht Blickrichtungen, im Uhrzeigersinn ab rechts, und ihre Animationen.
const DIRECTIONS: Array[Vector2] = [
	Vector2(1, 0), Vector2(0.70710678, 0.70710678), Vector2(0, 1), Vector2(-0.70710678, 0.70710678),
	Vector2(-1, 0), Vector2(-0.70710678, -0.70710678), Vector2(0, -1), Vector2(0.70710678, -0.70710678),
]
const DIRECTION_NAMES: Array[String] = [
	"right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right",
]
## Erst wenn der Joystick so weit von der Blickrichtung abweicht, dreht sich die
## Figur (etwas mehr als die Hälfte von 45 Grad, damit sie an der Grenze nicht zittert).
const TURN_ANGLE := deg_to_rad(27.0)
## Steht ein Monster höchstens so weit neben der Blickrichtung, geht der Schlag genau darauf.
const SWORD_AIM_ANGLE := deg_to_rad(50.0)
const FIREBALL := preload("res://scenes/spells/fireball.tscn")
const GHOST_WAVE := preload("res://scenes/spells/ghost_wave.gd")
const FLAME_BURST := preload("res://assets/fx/explosion.png")
const FLAME_COLOR := Color("ff9a3c")
const WEB_COLOR := Color(0.72, 0.8, 1.0)
const POISON_COLOR := Color(0.68, 1.0, 0.55)
## Gift kostet alle paar Sekunden einen Lebenspunkt, der Schild hilft nicht. Der
## letzte Punkt bleibt immer: Gift allein bringt niemanden um.
const POISON_TICK := 1.25
const WHIRL := preload("res://assets/fx/rundum.png")
## Sense: So viel weiter als ihre Reichweite geht der Schwung rundherum.
const WHIRL_EXTRA := 12.0
## Königsklaue: So viele Treffer geben einen Lebenspunkt zurück.
const DRAIN_HITS := 5
const FROST_WAVE := preload("res://scenes/spells/frost_wave.tscn")
const DAMAGE_NUMBER := preload("res://scenes/fx/damage_number.tscn")
const SPARK := preload("res://assets/fx/spark.png")
const SHIELD_COLOR := Color("9fd4ff")
const HEAL_COLOR := Color("8cf08c")

@export var move_speed := 80.0
@export var sword_hit_radius := 10.0
## Lebenspunkte. 4 Punkte sind ein Herz.
@export var max_health := 12
## So lange ist die Figur nach einem Treffer unverwundbar (sie blinkt).
@export var invulnerable_time := 0.8

## Das Schwert in der Hand. Kommt aus der Tasche (GameState).
var weapon: WeaponData
## Blickrichtung, immer eine der acht Richtungen.
var facing := Vector2.DOWN
var health := 0
## Schild-Punkte, 4 sind ein Schild-Symbol. Ohne Schild immer 0.
var shield := 0
var max_shield := 0

var _attack_time_left := 0.0
var _cooldown_left := 0.0
var _hurt_time_left := 0.0
var _invulnerable_left := 0.0
var _knockback := Vector2.ZERO
var _dead := false
var _interact_target: Node = null
var _hit_shape := CircleShape2D.new()
var _interact_shape := CircleShape2D.new()
var _swing_time := 0.2
## Dorthin geht der laufende Schlag. Anders als `facing` ist das ein freier Winkel.
var _swing_direction := Vector2.DOWN
var _shake_left := 0.0
var _shake_strength := 0.0
var _combat_left := 0.0
var _blocked_hint_shown := false
var _shield_wait := 0.0
var _shield_flash := 0.0
var _cast_left := 0.0
var _slow_left := 0.0
var _poison_left := 0.0
var _poison_wait := 0.0
var _drain := 0
var _dust: CPUParticles2D
## So weit leuchtet die Laterne der Figur in dunklen Höhlen.
var light_radius := 96.0
## Wartezeiten der Zauber: Knopf (1 bis 3) → Sekunden.
var _spell_cooldowns := {1: 0.0, 2: 0.0, 3: 0.0}

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _sword: Sprite2D = $Sprite/Sword
@onready var _slash: Sprite2D = $Slash
@onready var _swing_sound: AudioStreamPlayer = $SwingSound
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _camera: Camera2D = $Camera2D
@onready var _shield_hit_sound: AudioStreamPlayer = $ShieldHitSound
@onready var _shield_break_sound: AudioStreamPlayer = $ShieldBreakSound
@onready var _shield_ready_sound: AudioStreamPlayer = $ShieldReadySound
@onready var _heal_sound: AudioStreamPlayer = $HealSound


func _ready() -> void:
	add_to_group(&"lichter")
	_add_dust()
	max_health = GameState.hearts * 4
	health = max_health
	GameState.hearts_changed.connect(_on_hearts_changed)
	_hit_shape.radius = sword_hit_radius
	_interact_shape.radius = 8.0
	_equip(GameState.equipped)
	GameState.equipped_changed.connect(_equip)
	_wear(GameState.armor)
	shield = max_shield
	GameState.armor_changed.connect(_wear)
	# Aus einem anderen Level gekommen: Herzen und Schild sind wie vorher.
	if GameState.carry_health > 0:
		health = mini(GameState.carry_health, max_health)
		shield = clampi(GameState.carry_shield, 0, max_shield)
		_shield_wait = GameState.armor.recharge_delay() if GameState.armor != null else 0.0
		GameState.carry_health = -1


## Ein neues Herz macht gleich alle Herzen voll.
func _on_hearts_changed(hearts: int) -> void:
	max_health = hearts * 4
	health = max_health
	health_changed.emit(health, max_health)


func is_alive() -> bool:
	return not _dead


func is_attacking() -> bool:
	return _attack_time_left > 0.0


## Was man gerade benutzen könnte (Kiste, Händler …) oder null.
func interact_target() -> Node:
	return _interact_target


func _process(delta: float) -> void:
	# Bildschirm-Wackeln bei harten Treffern.
	if _shake_left > 0.0:
		_shake_left -= delta
		var s := _shake_strength
		_camera.offset = Vector2(randf_range(-s, s), randf_range(-s, s)).round()
	else:
		_camera.offset = Vector2.ZERO
	if _shield_flash > 0.0:
		_shield_flash = maxf(_shield_flash - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	# Der Schild leuchtet kurz auf, wenn er einen Treffer abfängt.
	if _shield_flash > 0.0:
		var a := _shield_flash / 0.3
		draw_circle(Vector2(0, -8), 14.0, Color(SHIELD_COLOR, 0.35 * a))
		draw_arc(Vector2(0, -8), 14.0, 0.0, TAU, 24, Color(1, 1, 1, a), 1.0)


func _physics_process(delta: float) -> void:
	if _dead:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return

	_update_combat(delta)
	_update_shield(delta)
	for slot: int in _spell_cooldowns:
		_spell_cooldowns[slot] = maxf(_spell_cooldowns[slot] - delta, 0.0)
	_cast_left = maxf(_cast_left - delta, 0.0)
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_slow_left = maxf(_slow_left - delta, 0.0)
	_update_poison(delta)
	_sprite.modulate = WEB_COLOR if _slow_left > 0.0 else POISON_COLOR if _poison_left > 0.0 else Color.WHITE
	# Blinken, solange die Figur unverwundbar ist.
	_sprite.visible = _invulnerable_left <= 0.0 or fmod(_invulnerable_left, 0.12) < 0.07

	if _hurt_time_left > 0.0:
		# Kurz nach einem Treffer wird die Figur zurückgestoßen und kann nichts tun.
		_hurt_time_left -= delta
		velocity = _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		return

	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var attacking := _attack_time_left > 0.0
	# Während eines Schlags läuft man langsamer und dreht sich nicht.
	velocity = input * move_speed * (0.4 if attacking else 1.0) * (0.55 if _slow_left > 0.0 else 1.0)
	move_and_slide()
	if input.length() > 0.1 and not attacking and absf(facing.angle_to(input)) > TURN_ANGLE:
		facing = _eight_way(input)

	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_attack_time_left = maxf(_attack_time_left - delta, 0.0)
	_update_interact_target()
	if Input.is_action_just_pressed(&"attack"):
		if _interact_target != null and not attacking:
			_interact_target.call(&"interact", self)
			_update_interact_target()
		elif _cooldown_left <= 0.0:
			_attack()
			_explain_blocked()
	for slot: int in _spell_cooldowns:
		if Input.is_action_just_pressed("spell_%d" % slot):
			_cast(slot)

	_dust.emitting = velocity.length() > move_speed * 0.6
	_update_visuals(input)


# --- Kampf -----------------------------------------------------------------

func _attack() -> void:
	_swing_time = weapon.swing_time()
	_attack_time_left = _swing_time
	_cooldown_left = weapon.cooldown
	_swing_direction = _sword_direction()
	facing = _eight_way(_swing_direction)
	_sprite.stop()
	_sprite.play("attack_" + _direction_name(facing))
	_sprite.speed_scale = 0.2 / _swing_time
	_swing_sound.pitch_scale = randf_range(0.9, 1.1)
	_swing_sound.play()

	# Nachsehen, was vor der Figur steht, und alles Treffbare treffen.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hit_shape
	query.collision_mask = HITTABLE_MASK
	query.collide_with_areas = true  # Kugeln kann man zurückschlagen
	var hits := 0
	var kills := 0
	var struck: Array[Node] = []
	for target in _in_reach(query):
		if target != null and target.has_method(&"take_hit"):
			target.call(&"take_hit", weapon.total_damage(), _swing_direction, weapon.hit_color())
			if weapon.burn_damage() > 0 and target.has_method(&"apply_burn"):
				target.call(&"apply_burn", weapon.burn_damage())
			if weapon.slow_time() > 0.0 and target.has_method(&"apply_slow"):
				target.call(&"apply_slow", weapon.slow_time())
			if weapon.special == WeaponData.Special.FLAMMENSTOSS and target is Monster:
				_flame_burst(target as Monster)
			if target is Monster and (target as Monster).health <= 0:
				kills += 1
			hits += 1
			struck.append(target as Node)
	if weapon.special == WeaponData.Special.RUNDUMSCHLAG:
		var ring := OneShotFx.spawn(get_parent(), position + Vector2(0, -HAND_HEIGHT), WHIRL, 7, _swing_time + 0.08)
		ring.scale = Vector2.ONE * (weapon.reach + WHIRL_EXTRA) / 26.0
		ring.modulate = weapon.hit_color().lerp(Color.WHITE, 0.35)
		ring.rotation = _swing_direction.angle() - PI
	elif weapon.special == WeaponData.Special.LEBENSRAUB:
		_drain_life(struck)
	if weapon.special == WeaponData.Special.GEISTERWELLE:
		var wave: Node2D = GHOST_WAVE.new()
		wave.set(&"direction", _swing_direction)
		wave.set(&"damage", weapon.special_damage())
		wave.set(&"already_hit", struck)
		wave.position = position + _swing_direction * 14.0
		get_parent().add_child(wave)
	# Starke Schwerter lassen das Bild kurz wackeln.
	if hits > 0 and weapon.total_damage() >= 5:
		shake(0.12, 1.0 if weapon.total_damage() < 8 else 2.0)
	# Ein winziger Halt gibt dem letzten Treffer und schweren Waffen Wucht.
	var heavy := weapon.cooldown >= HEAVY_COOLDOWN and struck.any(func(n: Node) -> bool: return n is Monster)
	if kills > 0 or heavy:
		get_tree().call_group(&"level", &"freeze", 0.07 if heavy else 0.05)
		Settings.vibrate(35 if heavy else 20, 0.4)


## Alles, was das Schwert erreicht. Bei langen Waffen zählt auch, was direkt vor
## der Figur steht und nicht nur, was an der Spitze ist.
func _in_reach(query: PhysicsShapeQueryParameters2D) -> Array[Object]:
	var found: Array[Object] = []
	if weapon.special == WeaponData.Special.RUNDUMSCHLAG:
		# Die Sense schwingt einmal ganz um die Figur herum.
		var circle := CircleShape2D.new()
		circle.radius = weapon.reach + WHIRL_EXTRA
		query.shape = circle
		query.transform = Transform2D(0.0, global_position + Vector2(0, -HIT_HEIGHT))
		for hit in get_world_2d().direct_space_state.intersect_shape(query, 32):
			if not found.has(hit["collider"]):
				found.append(hit["collider"])
		return found
	var distance := weapon.reach
	while true:
		query.transform = Transform2D(0.0, global_position + Vector2(0, -HIT_HEIGHT) + _swing_direction * distance)
		for hit in get_world_2d().direct_space_state.intersect_shape(query, 16):
			if not found.has(hit["collider"]):
				found.append(hit["collider"])
		if distance <= 12.0:
			return found
		distance = maxf(distance - 10.0, 8.0)
	return found


## Wohin der Schlag geht: auf das nächste Monster in Reichweite, das ungefähr vor
## der Figur steht, sonst geradeaus. So geht kein Schlag knapp daneben.
func _sword_direction() -> Vector2:
	var best := facing
	var best_distance := INF
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		var to := monster.global_position - global_position
		# Große Monster erreicht das Schwert schon am Rand.
		var distance := to.length() - monster.hit_range * 0.4
		if not monster.is_targetable() or distance > weapon.reach + sword_hit_radius + 4.0 or distance >= best_distance:
			continue
		if to.length() > 1.0 and absf(facing.angle_to(to)) <= SWORD_AIM_ANGLE:
			best_distance = distance
			best = to.normalized()
	return best


## Glutklinge: Jeder Treffer explodiert und verbrennt auch die Monster daneben.
func _flame_burst(target: Monster) -> void:
	var fx := OneShotFx.spawn(get_parent(), target.position + Vector2(0, -6), FLAME_BURST, 9, 0.3)
	fx.modulate.a = 0.8
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		var to := monster.global_position - target.global_position
		if monster != target and to.length() < 34.0:
			monster.take_hit(weapon.special_damage(), to.normalized(), FLAME_COLOR)


## Königsklaue: Alle paar Treffer kommt ein bisschen Leben zurück.
func _drain_life(struck: Array[Node]) -> void:
	for target in struck:
		if target is Monster:
			_drain += 1
	if _drain >= DRAIN_HITS:
		_drain -= DRAIN_HITS
		if health < max_health:
			_gain_health(1)


## Schlangenbiss und Giftwolken: Das Gift zehrt langsam am Leben.
func apply_poison(time: float) -> void:
	if _dead:
		return
	if _poison_left <= 0.0:
		_poison_wait = POISON_TICK
		GameState.notice.emit("Vergiftet! Heilen hilft sofort.", Color("b6f27a"))
		poison_changed.emit(true)
	_poison_left = maxf(_poison_left, time)


func is_poisoned() -> bool:
	return _poison_left > 0.0


func _cure() -> void:
	if _poison_left > 0.0:
		_poison_left = 0.0
		poison_changed.emit(false)


func _update_poison(delta: float) -> void:
	if _poison_left <= 0.0:
		return
	_poison_left -= delta
	_poison_wait -= delta
	if _poison_wait <= 0.0:
		_poison_wait += POISON_TICK
		if health > 1:
			health -= 1
			health_changed.emit(health, max_health)
			_show_number("1", POISON_COLOR)
	if _poison_left <= 0.0:
		poison_changed.emit(false)


## Spinnennetz: eine Weile langsamer laufen.
func apply_slow(time: float) -> void:
	if not _dead:
		_slow_left = maxf(_slow_left, time)


func shake(duration: float, strength: float) -> void:
	_shake_left = duration
	_shake_strength = strength


## false, solange die Figur nach einem Treffer blinkt.
func can_be_hurt() -> bool:
	return not _dead and _invulnerable_left <= 0.0


## Wird von Monstern aufgerufen, wenn sie die Figur treffen.
func take_damage(amount: int, from_direction: Vector2) -> void:
	if _dead or _invulnerable_left > 0.0:
		return
	_invulnerable_left = invulnerable_time
	_shield_wait = GameState.armor.recharge_delay() if GameState.armor != null else 0.0
	# Zuerst fängt der Schild den Treffer ab, nur der Rest geht auf die Herzen.
	var blocked := mini(amount, shield)
	if blocked > 0:
		shield -= blocked
		shield_changed.emit(shield, max_shield)
		_shield_flash = 0.3
		(_shield_break_sound if shield == 0 else _shield_hit_sound).play()
		Settings.vibrate(40, 0.35)
		if blocked == amount:
			# Ganz abgewehrt: nur ein kleiner Schubs, man kann gleich weiterkämpfen.
			_knockback = from_direction.normalized() * KNOCKBACK_SPEED * 0.5
			_hurt_time_left = 0.08
			return
	health = maxi(health - (amount - blocked), 0)
	health_changed.emit(health, max_health)
	_hurt_sound.play()
	Settings.vibrate(90, 0.7)
	_hurt_time_left = 0.2
	_knockback = from_direction.normalized() * KNOCKBACK_SPEED
	_attack_time_left = 0.0
	_sword.visible = false
	_slash.visible = false
	_sprite.stop()
	_sprite.speed_scale = 1.0
	_sprite.play("hit_" + _direction_name(facing))
	if health <= 0:
		_die()


func heal(amount: int) -> void:
	if _dead:
		return
	_cure()
	if _gain_health(amount):
		OneShotFx.spawn(get_parent(), position + Vector2(0, -10), SPARK, 9, 0.6)


func _gain_health(amount: int) -> bool:
	var gained := mini(amount, max_health - health)
	if gained <= 0:
		return false
	health += gained
	health_changed.emit(health, max_health)
	_show_number("+%d" % gained, HEAL_COLOR)
	return true


func _show_number(text: String, color: Color) -> void:
	var number: Node2D = DAMAGE_NUMBER.instantiate()
	number.set(&"text", text)
	number.set(&"color", color)
	number.position = position + Vector2(0, -24)
	get_parent().add_child(number)


func _die() -> void:
	_dead = true
	_cure()
	Settings.vibrate(400, 0.9)
	_dust.emitting = false
	_sprite.visible = true
	_sprite.play("dead")
	# Monster sollen nicht mehr gegen die Figur laufen.
	collision_layer = 0
	if _interact_target != null:
		_interact_target = null
		interact_target_changed.emit(null)
	died.emit()


# --- Schild -------------------------------------------------------------------

func _wear(armor: ArmorData) -> void:
	max_shield = armor.shield_points() if armor != null else 0
	shield = mini(shield, max_shield)
	# Ein neuer Schild lädt in Ruhe sofort, im Kampf erst nach der üblichen Pause.
	_shield_wait = armor.recharge_delay() if armor != null and in_combat() else 0.3
	shield_changed.emit(shield, max_shield)


func _update_shield(delta: float) -> void:
	if shield >= max_shield:
		return
	_shield_wait -= delta
	if _shield_wait > 0.0:
		return
	_shield_wait = SHIELD_TICK
	shield += 1
	shield_changed.emit(shield, max_shield)
	if shield == max_shield:
		_shield_ready_sound.play()


# --- Zauber -------------------------------------------------------------------

## Wie viel der Wartezeit noch übrig ist: 1 = gerade gezaubert, 0 = bereit.
func spell_cooldown_ratio(slot: int) -> float:
	var spell := GameState.spell_in_slot(slot)
	var level := GameState.spell_level(spell) if spell != null else 0
	if level == 0:
		return 0.0
	return clampf(_spell_cooldowns[slot] / spell.cooldowns[level - 1], 0.0, 1.0)


func spell_cooldown_left(slot: int) -> float:
	return _spell_cooldowns[slot]


func _cast(slot: int) -> void:
	var spell := GameState.spell_in_slot(slot)
	if spell == null or _spell_cooldowns[slot] > 0.0:
		return
	var level := GameState.spell_level(spell)
	if level == 0:
		return
	var power: int = spell.power[level - 1]
	match spell.kind:
		SpellData.Kind.FEUERBALL:
			var ball := FIREBALL.instantiate()
			var aim := _aim_direction()
			if absf(aim.dot(facing)) < 0.95:
				facing = _eight_way(aim)
			ball.set(&"direction", aim)
			ball.set(&"damage", power)
			ball.position = position + aim * 8.0
			get_parent().add_child(ball)
		SpellData.Kind.FROSTWELLE:
			var wave := FROST_WAVE.instantiate()
			wave.set(&"damage", power)
			wave.set(&"freeze_time", spell.freeze_times[level - 1])
			wave.position = position
			get_parent().add_child(wave)
		SpellData.Kind.HEILUNG:
			if health >= max_health and not is_poisoned():
				GameState.notice.emit("Deine Herzen sind schon voll.", HEAL_COLOR)
				return
			heal(power)
			_heal_sound.play()
	_spell_cooldowns[slot] = spell.cooldowns[level - 1]
	if _attack_time_left <= 0.0:
		_cast_left = 0.2
		_sprite.stop()
		_sprite.speed_scale = 1.0
		_sprite.play("attack_" + _direction_name(facing))
	spell_cast.emit(spell)


## Richtung zum nächsten Monster, das etwa in Blickrichtung steht, sonst geradeaus.
func _aim_direction() -> Vector2:
	var best := facing
	var best_distance := AIM_RANGE
	for monster: Monster in get_tree().get_nodes_in_group(&"monsters"):
		var to := monster.global_position - global_position
		if monster.is_targetable() and to.length() < best_distance and to.normalized().dot(facing) > 0.5:
			best_distance = to.length()
			best = to.normalized()
	return best


# --- Schwert, Kisten und Gespräche ----------------------------------------------

## true, solange ein Monster hinter der Figur her ist (und kurz danach).
func in_combat() -> bool:
	return _combat_left > 0.0


func _update_combat(delta: float) -> void:
	_combat_left = maxf(_combat_left - delta, 0.0)
	for monster in get_tree().get_nodes_in_group(&"monsters"):
		if monster.has_method(&"is_hunting") and monster.call(&"is_hunting"):
			_combat_left = COMBAT_COOLDOWN
			return
	if _combat_left <= 0.0:
		_blocked_hint_shown = false


## Wer im Kampf vor einer Kiste zuschlägt, erfährt einmal, warum sie zu bleibt.
func _explain_blocked() -> void:
	var hunted := _combat_left >= COMBAT_COOLDOWN
	if hunted and not _blocked_hint_shown and _find_interactable() != null:
		_blocked_hint_shown = true
		GameState.notice.emit("Erst die Monster loswerden!", Color("ffb066"))

func _equip(new_weapon: WeaponData) -> void:
	weapon = new_weapon
	_sword.texture = weapon.texture
	# Den Griff an den Drehpunkt (die Hand) setzen.
	_sword.offset = Vector2(0, -weapon.texture.get_height() / 2.0)
	# Verzauberte Schwerter erkennt man an der Farbe von Klinge und Schwung.
	var enchanted := weapon.element != WeaponData.Element.NONE
	_sword.modulate = Color.WHITE.lerp(weapon.hit_color(), 0.35) if enchanted else Color.WHITE
	_slash.modulate = weapon.hit_color() if enchanted else Color.WHITE


func _update_interact_target() -> void:
	# Im Kampf ist der Aktionsknopf immer das Schwert.
	var found := null if in_combat() else _find_interactable()
	if found != _interact_target:
		_interact_target = found
		interact_target_changed.emit(found)


func _find_interactable() -> Node:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _interact_shape
	query.collision_mask = INTERACT_MASK
	# Zuerst genau geradeaus, dann etwas links und rechts davon. Sonst müsste man
	# sich vor einer Kiste ganz genau ausrichten.
	for turn: float in [0.0, -PI / 4.0, PI / 4.0]:
		query.transform = Transform2D(0.0, global_position + Vector2(0, -4) + facing.rotated(turn) * 10.0)
		for hit in get_world_2d().direct_space_state.intersect_shape(query, 4):
			var candidate: Object = hit["collider"]
			if candidate != null and candidate.has_method(&"can_interact") and candidate.call(&"can_interact"):
				return candidate as Node
	return null


# --- Darstellung ---------------------------------------------------------------

## Beim Laufen wirbeln die Füße ein bisschen Staub auf.
func _add_dust() -> void:
	_dust = CPUParticles2D.new()
	_dust.amount = 7
	_dust.lifetime = 0.4
	_dust.local_coords = false
	_dust.emitting = false
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(3, 1)
	_dust.direction = Vector2.UP
	_dust.spread = 60.0
	_dust.gravity = Vector2(0, 30)
	_dust.initial_velocity_min = 6.0
	_dust.initial_velocity_max = 14.0
	_dust.scale_amount_min = 1.0
	_dust.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.86, 0.8, 0.66, 0.65), Color(0.86, 0.8, 0.66, 0.0)])
	_dust.color_ramp = ramp
	_dust.show_behind_parent = true
	add_child(_dust)


func _update_visuals(input: Vector2) -> void:
	var dir := _direction_name(facing)
	if _attack_time_left > 0.0:
		_update_sword(1.0 - _attack_time_left / _swing_time)
		return

	_sword.visible = false
	_slash.visible = false
	if _cast_left > 0.0:
		return
	if input.length() > 0.1:
		_play("walk_" + dir)
		# Bei halb gedrücktem Joystick laufen auch die Beine langsamer.
		_sprite.speed_scale = clampf(input.length(), 0.5, 1.0)
	else:
		_play("idle_" + dir)
		_sprite.speed_scale = 1.0


func _update_sword(progress: float) -> void:
	# Das Schwert schwingt in einem Bogen von -75° bis +75° um die Schlagrichtung.
	var angle := _swing_direction.angle() - 1.3 + 2.6 * progress
	_sword.visible = true
	_sword.rotation = angle + PI / 2.0
	_sword.show_behind_parent = facing.y < -0.1

	# Der Schwung-Effekt ist im Bild nach unten gerichtet und wird passend gedreht.
	_slash.visible = true
	_slash.rotation = _swing_direction.angle() - PI / 2.0
	_slash.position = Vector2(0, -HAND_HEIGHT) + _swing_direction * 10.0
	_slash.frame = mini(int(progress * _slash.hframes), _slash.hframes - 1)


func _play(anim: String) -> void:
	if _sprite.animation != anim:
		_sprite.play(anim)


## Nummer der nächstgelegenen der acht Richtungen.
static func _direction_index(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (PI / 4.0)), 8)


static func _eight_way(v: Vector2) -> Vector2:
	return DIRECTIONS[_direction_index(v)]


static func _direction_name(dir: Vector2) -> String:
	return DIRECTION_NAMES[_direction_index(dir)]
