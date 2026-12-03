class_name Fighter
extends CharacterBody2D
## A fighter: body, movement, moves, shield, damage % and state machine (docs/specs/fighter.md,
## docs/specs/moves.md). The Match advances it one tick at a time with tick(); it has no
## _physics_process of its own. A character's own mechanics are FighterAbility objects made from
## its move set (docs/specs/architecture.md#abilities); this script only calls their hooks.

enum State {
	IDLE, RUN, CROUCH, AIR, ATTACK, SHIELD, SHIELD_DROP, SHIELD_BREAK, HITSTUN, HELPLESS, KO,
	SPOT_DODGE, ROLL, AIR_DODGE, LEDGE, LEDGE_CLIMB, TRIPPED, HELD, DASH, SPRINT,
}

## One tick of game time, in seconds (the game runs at 60 ticks per second).
const DELTA := 1.0 / 60.0
## Collision layer of pass-through platforms (docs/specs/architecture.md#collision-layers).
const STAGE_PLATFORM_LAYER := 2
const MAX_PERCENT := 999.0
## A ceiling whose normal leans sideways at least this much is sloped (see
## _keep_rise_along_slopes()); less is flat.
const SLOPE_MIN_NORMAL_X := 0.05
## No move in progress.
const NO_MOVE := &""
## Normal attacks (ground and air) end when they land; specials have their own landing rules.
const NORMALS: Array[StringName] = [&"jab", &"down_tilt", &"up_tilt", &"side_tilt",
		&"neutral_air", &"forward_air", &"back_air", &"up_air", &"down_air"]
## Default special phases that end by their own rule, not after total_frames (an ability's phases
## end by the ability's rule).
const OPEN_ENDED: Array[StringName] = [&"neutral_special_charge", &"down_special_dive", &"up_special"]
## Grounded states a trip (a banana peel) can't catch.
const UNTRIPPABLE: Array[State] = [State.LEDGE, State.LEDGE_CLIMB, State.KO, State.TRIPPED]

## Its tuning numbers and move set. Setting it makes the move set's abilities.
@export var stats: FighterStats:
	set(value):
		stats = value
		_make_abilities()

## 0 for P1, 1 for P2. Set by the Match.
var player_index: int = 0
## Which character this is (its sprites are in assets/fighters/<id>/); set by the Match.
var character_id: String = CharacterData.DEFAULT_ID
## 1 = facing right, -1 = facing left.
var facing: int = 1
var state: State = State.IDLE
## Ticks spent in the current state; 1 on the tick the state is entered.
var state_frame: int = 0
var jumps_left: int = 0
## The move in progress while in ATTACK: a MoveSet property name (e.g. &"jab"), a default
## special's phase (&"neutral_special_charge", &"down_special_dive"), or an ability's phase.
var move: StringName = NO_MOVE
## Damage taken; knockback grows with it.
var percent: float = 0.0
var shield_health: float = 0.0
## Up special can be used once per stay in the air.
var up_special_available: bool = true
## Set by the Match each tick: a default projectile of this fighter's is still out (read by the
## trained CPU's observation; throwing again is up to can_throw()).
var has_projectile: bool = false
## Ticks until each throwing move may throw again, by move name (note_throw(), can_throw()).
var _throw_wait: Dictionary[StringName, int] = {}
## Lives left; the Match takes one on a KO.
var stocks: int = 0
## Ticks left in which the fighter can't be hit (after respawning). Counted down by the Match.
var invulnerable_frames: int = 0
## The air dodge can be used once per stay in the air.
var air_dodge_available: bool = true
## The ledge the fighter hangs from or climbs up (or is pulled to by an ability), or null.
var ledge: Ledge = null
## Who holds this fighter (state HELD: it can't act and the holder's ability places it), or null.
var held_by: Fighter = null
## The fighter this one holds (an ability's throw or reel), and which way it faced at the catch.
var throwing: Fighter = null
var throw_facing: int = 1
## The up special has launched (it becomes HELPLESS once it stops rising).
var launched: bool = false
## This fighter's abilities, in move set order.
var abilities: Array[FighterAbility] = []
## Ground modifiers (docs/specs/fighter.md#ground-modifiers): set by something on the floor (an
## entity) for the fighter's next tick only, then back to 1. ground_accel and ground_friction
## ×ground_grip (low = slippery), run_speed ×ground_speed, the ground jump ×ground_jump.
var ground_grip: float = 1.0
var ground_speed: float = 1.0
var ground_jump: float = 1.0

## True from a ground jump until the fighter stops rising or releases jump.
var _can_short_hop: bool = false
## Fast-falling: falls at fast_fall_speed until landing, a double jump, a hit or an up special.
var _fast_falling: bool = false
## Ticks down has been held (0 = not held; the press is 1). A down press fast-falls only once
## held for more than fast_fall_delay, so down then A is a down air.
var _down_hold_ticks: int = 0
## The held down press aimed a move: it doesn't fast-fall until down is pressed again.
var _down_press_used: bool = false
## The held down was pressed while rising from a double jump (it may cancel the rise).
var _down_pressed_in_double_jump_rise: bool = false
## Ticks left before pass-through platforms become solid again after dropping through one.
var _drop_through_frames_left: int = 0
## Ticks since down was last pressed (a second press soon after drops through a platform).
var _ticks_since_down_press: int = 1000
## The side held last (−1/1, 0 none) and ticks since it was let go (pressing it again soon after
## dashes).
var _last_side: int = 0
var _ticks_since_side_held: int = 1000
## The move in progress has been in the air; a normal attack then ends on landing.
var _move_airborne: bool = false
## Player indexes the move in progress has hit (each move hits a fighter once).
var _hit_victims: Array[int] = []
## How long the current hitstun lasts.
var _hitstun_frames: int = 0
## Ticks the shield can't be lowered or jumped out of, after blocking a hit.
var _block_stun: int = 0
## The neutral special's punch, with its charge applied.
var _charged_punch: MoveData
## Which way the roll in progress goes: -1 left, 1 right.
var _roll_direction: int = 0
## Ticks left before a ledge can be grabbed again, after leaving one.
var _ledge_regrab_left: int = 0
## The next ledge grab gives intangibility: true after touching the ground, a hit or a spawn.
var _ledge_intangibility_earned: bool = true
## The current ledge grab gave intangibility.
var _ledge_intangible: bool = false
## Down was held on the last tick (a fighter holding down doesn't grab ledges).
var _down_held: bool = false
## How long the current trip lasts.
var _trip_frames: int = 0
## How long the current stun lasts (SHIELD_BREAK from stun()); 0 = a shield break.
var _stun_frames: int = 0
## The ground modifiers taken for this tick.
var _grip: float = 1.0
var _ground_speed: float = 1.0
var _ground_jump: float = 1.0

@onready var _body_shape := $BodyShape as CollisionShape2D
@onready var _body_offset := _body_shape.position
@onready var _standing_hurtbox := $Hurtbox/Standing as CollisionShape2D
@onready var _crouching_hurtbox := $Hurtbox/Crouching as CollisionShape2D


## Makes one ability for every AbilityData in the move set: on its moves (top to bottom), then on
## the move set itself.
func _make_abilities() -> void:
	abilities.clear()
	if stats == null or stats.moveset == null:
		return
	var moveset := stats.moveset
	for property in moveset.get_property_list():
		if not property.usage & PROPERTY_USAGE_STORAGE:
			continue
		var value: Variant = moveset.get(property.name)
		if value is MoveData and (value as MoveData).ability != null:
			_add_ability((value as MoveData).ability, property.name)
	if moveset.ability != null:
		_add_ability(moveset.ability, &"")


func _add_ability(ability_data: AbilityData, ability_slot: StringName) -> void:
	var made := ability_data.create_ability()
	if made == null:
		return
	made.fighter = self
	made.data = ability_data
	made.slot = ability_slot
	abilities.append(made)


## The fighter's ability of class `type` (e.g. RopeAbility), or null.
func ability(type: Script) -> FighterAbility:
	for a in abilities:
		if is_instance_of(a, type):
			return a
	return null


## The ability whose phase `phase` is, or null.
func _phase_owner(phase: StringName) -> FighterAbility:
	for a in abilities:
		if phase in a.phases():
			return a
	return null


## True if the move in progress is the special `special_slot` (&"up_special", …) or one of the
## phases of an ability on it.
func in_special(special_slot: StringName) -> bool:
	if state != State.ATTACK:
		return false
	if move == special_slot:
		return true
	var owner := _phase_owner(move)
	return owner != null and owner.slot == special_slot


## True if an ability takes over the default behaviour of `default_move` (FighterAbility.replaces()).
func replaced(default_move: StringName) -> bool:
	for a in abilities:
		if a.replaces(default_move):
			return true
	return false


## Which special the input asks for: up, then down, then sideways, else neutral.
static func special_direction(input: FighterInput) -> StringName:
	if input.up_held:
		return &"up_special"
	if input.down_held:
		return &"down_special"
	if input.move_x != 0.0:
		return &"side_special"
	return &"neutral_special"


## The middle of the body, in world coordinates (KO checks, the camera, the CPU).
func get_center() -> Vector2:
	return global_position + ($BodyShape as CollisionShape2D).position


## Where this fighter can be hit, in world coordinates: smaller while crouching.
func get_hurtbox_rect() -> Rect2:
	var low := state == State.CROUCH or state == State.TRIPPED
	var shape := _crouching_hurtbox if low else _standing_hurtbox
	var s := size_scale()
	var size := (shape.shape as RectangleShape2D).size * s
	var center := global_position + (shape.global_position - global_position) * s
	return Rect2(center - size / 2.0, size)


## How big the fighter is (1 = normal; abilities can change it): body, hurtbox, hitboxes and sprite
## scale from the feet.
func size_scale() -> float:
	var s := 1.0
	for a in abilities:
		s *= a.size_scale()
	return s


## Run and air speed ×this.
func speed_scale() -> float:
	var s := 1.0
	for a in abilities:
		s *= a.speed_scale()
	return s


## Its weight now: the stats' weight times every ability's weight_scale() (a balloon is lighter).
func weight() -> float:
	var w := stats.weight
	for a in abilities:
		w *= a.weight_scale()
	return w


## A move's hit values as this fighter deals them (abilities can make them stronger).
func boosted(data: MoveData, special: bool) -> MoveData:
	for a in abilities:
		data = a.modify_hit(data, special)
	return data


## A projectile's hit values when thrown now.
func projectile_data(data: MoveData) -> MoveData:
	for a in abilities:
		data = a.modify_projectile(data)
	return data


## The share of a landed normal attack's damage that heals this fighter, else 0.
func lifesteal() -> float:
	var share := 0.0
	for a in abilities:
		share += a.lifesteal()
	return share


## Scales the body shape to size_scale() (from the feet). Abilities call it when the size changes.
func apply_size() -> void:
	if not is_node_ready():
		return
	var s := size_scale()
	_body_shape.scale = Vector2(s, s)
	_body_shape.position = _body_offset * s


## False while KO'd, invulnerable, intangible, held, or while an ability says so.
func can_be_hit() -> bool:
	if state == State.KO or state == State.HELD or invulnerable_frames > 0 or is_intangible():
		return false
	for a in abilities:
		if not a.can_be_hit():
			return false
	return true


## Caught by `holder` (an ability's grab or lasso): can't act and isn't moved by physics until
## let go.
func become_held(holder: Fighter) -> void:
	held_by = holder
	state = State.HELD
	state_frame = 0
	velocity = Vector2.ZERO
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_fast_falling = false
	if ledge != null:
		ledge = null
		_ledge_regrab_left = stats.ledge_regrab_frames


## On a dodge's intangible frames, early in a ledge grab (if earned) and while climbing up, hits
## pass through the fighter (docs/specs/fighter.md#dodges).
## Ticks of hitstun left (0 when not in HITSTUN), for the snapshot.
func hitstun_frames_left() -> int:
	return maxi(_hitstun_frames - state_frame, 0) if state == State.HITSTUN else 0


func is_intangible() -> bool:
	match state:
		State.SPOT_DODGE:
			return _between(state_frame, stats.spot_dodge_intangible_start, stats.spot_dodge_intangible_end)
		State.ROLL:
			return _between(state_frame, stats.roll_intangible_start, stats.roll_intangible_end)
		State.AIR_DODGE:
			return _between(state_frame, stats.air_dodge_intangible_start, stats.air_dodge_intangible_end)
		State.LEDGE:
			return _ledge_intangible and state_frame <= stats.ledge_intangible_frames
		State.LEDGE_CLIMB:
			return true
	return false


static func _between(frame: int, first: int, last: int) -> bool:
	return frame >= first and frame <= last


## True if the fighter may grab `target` now (docs/specs/fighter.md#ledge): airborne and falling
## (or in a launched up special), not holding down, not just off a ledge, on the outer side of
## the corner, with the corner inside its grab box. The Match checks who else holds it.
func can_grab_ledge(target: Ledge) -> bool:
	if _ledge_regrab_left > 0 or _down_held or is_on_floor():
		return false
	var able := false
	match state:
		State.AIR, State.HELPLESS, State.AIR_DODGE:
			able = velocity.y >= 0.0
		State.ATTACK:
			able = move == &"up_special" and launched
	if not able or (global_position.x - target.point.x) * target.side < 0.0:
		return false
	var box := stats.ledge_grab_box
	var s := size_scale()
	return Rect2(box.position * s, box.size * s).has_point(target.point - global_position)


## Hangs from `target`: snaps below the corner facing the stage, stops, and gets the double jump,
## up special and air dodge back. Called by the Match after the fighters moved, so this tick
## counts as the first frame of LEDGE.
func grab_ledge(target: Ledge) -> void:
	ledge = target
	global_position = hang_position()
	velocity = Vector2.ZERO
	facing = -target.side
	state = State.LEDGE
	state_frame = 1
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_fast_falling = false
	_can_short_hop = false
	jumps_left = stats.max_air_jumps
	up_special_available = true
	air_dodge_available = true
	_ledge_intangible = _ledge_intangibility_earned
	_ledge_intangibility_earned = false


## Knocked out by the Match (it left the blast zone): stops, cancels everything and waits, hidden,
## until the Match respawns it with spawn_at().
func knock_out() -> void:
	state = State.KO
	state_frame = 0
	velocity = Vector2.ZERO
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_hit_victims.clear()
	ledge = null
	release_held()
	held_by = null


## Lets go of a fighter it was holding (it falls, free), e.g. when knocked out mid-throw.
func release_held() -> void:
	if throwing != null:
		throwing.held_by = null
		throwing.state = State.AIR
		throwing.state_frame = 0
		throwing = null


## The data of the move in progress (the charged punch for the neutral special), or null when
## there's none or the phase has no data of its own (charging).
func current_move() -> MoveData:
	if state != State.ATTACK or move == NO_MOVE:
		return null
	if move == &"neutral_special":
		# The charged punch, or a summon's own data (it has no charge).
		return _charged_punch if _charged_punch != null else stats.moveset.neutral_special
	if move == &"neutral_special_charge":
		return null
	var owner := _phase_owner(move)
	if owner != null:
		return owner.phase_data(move)
	return stats.moveset.get(move) as MoveData


## True on the move's active frames.
func is_hitbox_active() -> bool:
	var data := current_move()
	return data != null and data.is_active_frame(state_frame)


## True while the hitbox is an ability's grab box (it catches; it never hits).
func is_grab_box() -> bool:
	for a in abilities:
		if a.is_grab_box():
			return true
	return false


## The move's hitbox in world coordinates, mirrored to the facing side.
func get_hitbox_rect() -> Rect2:
	var data := current_move()
	if data == null:
		return Rect2()
	var owner := _phase_owner(move)
	if owner != null:
		return owner.phase_hitbox(move, data)
	return hitbox_rect_of(data)


## `data`'s hitbox at this fighter's position, facing and size.
func hitbox_rect_of(data: MoveData) -> Rect2:
	var s := size_scale()
	var center := global_position + Vector2(data.hitbox_center.x * facing, data.hitbox_center.y) * s
	return Rect2(center - data.hitbox_size * s / 2.0, data.hitbox_size * s)


## True on the side special's last startup frame: the Match then adds this fighter's projectile.
func wants_projectile() -> bool:
	return state == State.ATTACK and move == &"side_special" \
			and state_frame == stats.moveset.side_special.startup \
			and not replaced(&"side_special")


## True if a trip can catch this fighter now: on the ground, hittable, not hanging or down.
func can_trip() -> bool:
	return is_on_floor() and state not in UNTRIPPABLE and can_be_hit()


## Slips (a banana peel): takes `damage`, stops, and lies on the floor for `frames` ticks.
func trip(damage: float, frames: int) -> void:
	percent = minf(percent + damage, MAX_PERCENT)
	velocity.x = 0.0
	state = State.TRIPPED
	state_frame = 0
	_trip_frames = frames
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_fast_falling = false
	_can_short_hop = false


func has_hit(victim_index: int) -> bool:
	return victim_index in _hit_victims


## Remembers that the move in progress hit this fighter, so it can't hit them again.
func register_hit(victim_index: int) -> void:
	_hit_victims.append(victim_index)


## Forgets who the move in progress hit (a new part of the move can hit them again).
func clear_hit_victims() -> void:
	_hit_victims.clear()


## Ends a fast fall (an ability's hop or dive).
func stop_fast_fall() -> void:
	_fast_falling = false


## The held down press was used by the move (an ability steering with it): it doesn't fast-fall
## until down is pressed again.
func use_down_press() -> void:
	_down_press_used = true


## Tells the abilities this fighter's own hit landed on `victim`.
func hit_dealt(victim: Fighter) -> void:
	for a in abilities:
		a.on_hit_dealt(victim)


## Which way `data` launches a victim whose center is at `victim_center`: 1 = right, -1 = left.
func knockback_side(data: MoveData, victim_center: Vector2) -> int:
	if data.direction == MoveData.Direction.AWAY:
		var dx := victim_center.x - get_center().x
		if dx != 0.0:
			return 1 if dx > 0.0 else -1
	return facing


## Gets hit by `data` (docs/specs/moves.md#damage--and-knockback): takes the damage, is launched
## toward `side` with knockback that grows with its %, and is stunned. `attacker_x` is where the
## attacker stood when the hit was collected; the victim turns to face it.
func take_hit(data: MoveData, side: int, attacker_x: float) -> void:
	percent = minf(percent + data.damage, MAX_PERCENT)
	var speed := (data.base_knockback + data.knockback_growth * percent) / weight()
	var angle := deg_to_rad(data.angle_deg)
	velocity = Vector2(cos(angle) * speed * side, -sin(angle) * speed)
	if velocity.y > 0.0 and is_on_floor():
		# A spike on a standing fighter bounces it up instead of driving it into the floor.
		velocity.y = -velocity.y
	# Set directly, not with set_state(): a hit during hitstun restarts it.
	state = State.HITSTUN
	state_frame = 0
	_hitstun_frames = maxi(stats.min_hitstun, roundi(speed * stats.hitstun_per_knockback))
	var to_attacker := attacker_x - global_position.x
	if to_attacker != 0.0:
		facing = 1 if to_attacker > 0.0 else -1
	elif side != 0:
		facing = -side
	jumps_left = stats.max_air_jumps
	up_special_available = true
	air_dodge_available = true
	_ledge_intangibility_earned = true
	if ledge != null:
		ledge = null
		_ledge_regrab_left = stats.ledge_regrab_frames
	_fast_falling = false
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_can_short_hop = false


## Blocks `data` with the shield (docs/specs/fighter.md#shield): no damage or knockback, but the
## shield loses health, the shielder is pushed toward `side`, and the shield is held for a while.
func block_hit(data: MoveData, side: int) -> void:
	shield_health -= data.damage * stats.shield_damage_scale
	velocity.x = side * stats.block_pushback
	_block_stun = maxi(4, roundi(data.damage * 0.8))
	if shield_health <= 0.0:
		_break_shield()


## Puts the fighter at a spawn point, standing still: IDLE, 0 %, full shield, jumps and up special
## restored, platforms solid, every ability back to its start.
func spawn_at(spawn_position: Vector2, spawn_facing: int) -> void:
	global_position = spawn_position
	facing = spawn_facing
	velocity = Vector2.ZERO
	state = State.IDLE
	state_frame = 0
	invulnerable_frames = 0
	jumps_left = stats.max_air_jumps
	move = NO_MOVE
	percent = 0.0
	shield_health = stats.shield_max
	up_special_available = true
	has_projectile = false
	_throw_wait.clear()
	_can_short_hop = false
	_fast_falling = false
	_down_hold_ticks = 0
	_down_press_used = false
	_down_pressed_in_double_jump_rise = false
	_drop_through_frames_left = 0
	_ticks_since_down_press = 1000
	_last_side = 0
	_ticks_since_side_held = 1000
	_hit_victims.clear()
	_block_stun = 0
	_charged_punch = null
	launched = false
	air_dodge_available = true
	ledge = null
	_ledge_regrab_left = 0
	_ledge_intangibility_earned = true
	_ledge_intangible = false
	_down_held = false
	_stun_frames = 0
	held_by = null
	throwing = null
	for a in abilities:
		a.reset()
	apply_size()
	set_collision_mask_value(STAGE_PLATFORM_LAYER, true)


## True when `move_name` may throw now: `throw_cooldown` ticks have passed since its last throw
## (docs/specs/moves.md#side-special--projectile).
func can_throw(move_name: StringName) -> bool:
	return _throw_wait.get(move_name, 0) <= 0


## Call on the tick `move_name` throws its projectile: the next throw waits `throw_cooldown` ticks.
func note_throw(move_name: StringName) -> void:
	_throw_wait[move_name] = stats.throw_cooldown


func _count_down_throws() -> void:
	for move_name: StringName in _throw_wait.keys():
		_throw_wait[move_name] -= 1
		if _throw_wait[move_name] <= 0:
			_throw_wait.erase(move_name)


## Advances the fighter by one tick. Must run inside a physics frame, because move_and_slide()
## takes its time step from the physics engine (which is 1/60 s there).
func tick(input: FighterInput) -> void:
	assert(Engine.is_in_physics_frame(), "Fighter.tick() must run inside a physics frame")
	_take_ground_modifiers()
	_count_down_hold(input)
	_count_down_throws()
	if state == State.KO:
		return
	if state == State.HELD:
		# Placed by the holder's ability; nothing of its own.
		state_frame += 1
		return
	for a in abilities:
		a.before_tick(input)
	_end_finished_state(input)
	match state:
		State.AIR:
			_air_actions(input)
		State.IDLE, State.RUN, State.DASH, State.SPRINT, State.CROUCH:
			_ground_actions(input)
		State.SHIELD:
			_shield_actions(input)
		State.ATTACK:
			_special_phases(input)
		State.LEDGE:
			_ledge_actions(input)
	_update_shield_health()

	var placer := _placing_ability()
	if placer != null:
		placer.place()  # An ability places the fighter itself (no physics).
	elif state == State.LEDGE or state == State.LEDGE_CLIMB:
		# Hanging and climbing are placed directly, without physics.
		_hold_ledge()
	else:
		_apply_movement(input)
		_update_platform_collision(input)
		var before_slide := velocity
		move_and_slide()
		_keep_rise_along_slopes(before_slide)
		_after_move(input)
		if is_on_floor():
			_ledge_intangibility_earned = true
	_count_down_drop_through()
	for a in abilities:
		a.after_tick(input)
	_update_platform_collision(input)
	_ledge_regrab_left = maxi(_ledge_regrab_left - 1, 0)
	_down_held = input.down_held
	if input.down_pressed:
		_ticks_since_down_press = 0
	_ticks_since_down_press += 1
	if input.move_x != 0.0:
		_last_side = int(signf(input.move_x))
		_ticks_since_side_held = 0
	_ticks_since_side_held += 1
	state_frame += 1


func _placing_ability() -> FighterAbility:
	for a in abilities:
		if a.places_fighter():
			return a
	return null


## Counts how long down has been held; a new press starts fresh (not used by a move yet).
func _count_down_hold(input: FighterInput) -> void:
	if not input.down_held:
		_down_hold_ticks = 0
		return
	_down_hold_ticks += 1
	if _down_hold_ticks == 1:
		_down_press_used = false
		_down_pressed_in_double_jump_rise = _is_double_jump_rising()


## Rising from a double jump: an air jump used, and nothing since has given it back.
func _is_double_jump_rising() -> bool:
	return velocity.y < 0.0 and jumps_left < stats.max_air_jumps and not is_on_floor()


## Leaves a state whose time is up. Runs first, so the fighter can act that same tick.
func _end_finished_state(input: FighterInput) -> void:
	match state:
		State.ATTACK:
			var owner := _phase_owner(move)
			var finished := false
			if owner != null:
				finished = owner.phase_finished(move)
			elif move not in OPEN_ENDED:
				finished = state_frame >= current_move().total_frames()
			if finished:
				move = NO_MOVE
				if is_on_floor():
					up_special_available = true  # A move that ends standing counts as landed.
				set_state(_free_state(input))
		State.HITSTUN:
			if state_frame >= _hitstun_frames:
				set_state(_free_state(input))
		State.TRIPPED:
			if state_frame >= _trip_frames:
				set_state(_free_state(input))
		State.SHIELD_DROP:
			if state_frame >= stats.shield_drop_frames:
				set_state(_free_state(input))
		State.SHIELD_BREAK:
			if _stun_frames > 0 and state_frame >= _stun_frames:
				_stun_frames = 0
				set_state(_free_state(input))
			elif _stun_frames == 0 and state_frame >= stats.shield_break_frames:
				shield_health = stats.shield_reset_health
				set_state(_free_state(input))
		State.SPOT_DODGE:
			if state_frame >= stats.spot_dodge_frames:
				set_state(_after_dodge_state(input))
		State.ROLL:
			if state_frame >= stats.roll_frames:
				velocity.x = 0.0
				facing = -_roll_direction
				set_state(_after_dodge_state(input))
		State.AIR_DODGE:
			if state_frame >= stats.air_dodge_frames:
				set_state(State.AIR)
		State.LEDGE:
			if state_frame >= stats.ledge_max_hang:
				_let_go()
		State.LEDGE_CLIMB:
			if state_frame >= stats.ledge_climb_frames:
				ledge = null
				set_state(State.IDLE)


## After a ground dodge: back to the shield if it's still held, else free.
func _after_dodge_state(input: FighterInput) -> State:
	if input.shield_held and shield_health > 0.0 and is_on_floor():
		return State.SHIELD
	return _free_state(input)


## The state a fighter that can act is in, given where it is.
func _free_state(input: FighterInput) -> State:
	if not is_on_floor():
		return State.AIR
	if input.down_held:
		return State.CROUCH
	return State.RUN if input.move_x != 0.0 else State.IDLE


## False if an ability takes the normal attacks away.
func _has_normals() -> bool:
	for a in abilities:
		if not a.allows_normals():
			return false
	return true


## IDLE/RUN/DASH/SPRINT/CROUCH, first that applies: attack, special, drop through a platform (jump
## with down held), jump, shield, drop through a platform (down pressed twice), crouch, dash, keep
## dashing, sprint, walk, stand (docs/specs/fighter.md#sprint).
func _ground_actions(input: FighterInput) -> void:
	if input.attack_pressed and _has_normals():
		_start_move(_pick_normal(input), input)
	elif input.special_pressed and _pick_special(input) != NO_MOVE:
		_start_move(_pick_special(input), input)
	elif input.jump_pressed and input.down_held and _is_on_pass_through_platform():
		_drop_through()
	elif input.jump_pressed:
		_jump()
	elif input.shield_held and shield_health > 0.0:
		if not _try_dodge(input):
			set_state(State.SHIELD)
	elif _is_double_tap(input) and _is_on_pass_through_platform():
		_drop_through()
	elif input.down_held:
		_turn_toward(input.move_x)
		set_state(State.CROUCH)
	elif _starts_dash(input):
		_turn_toward(input.side_pressed)
		state = State.DASH
		state_frame = 0  # Set directly: a dash dance starts a new dash.
	elif state == State.DASH and state_frame < stats.dash_frames:
		pass
	elif input.move_x != 0.0 and (state == State.DASH or state == State.SPRINT) \
			and signf(input.move_x) == facing:
		set_state(State.SPRINT)
	elif input.move_x != 0.0:
		_turn_toward(input.move_x)
		set_state(State.RUN)
	else:
		set_state(State.IDLE)


## A side pressed again within sprint_double_tap_frames of letting go of it (not from a crouch), or
## the opposite side pressed during a dash (a dash dance).
func _starts_dash(input: FighterInput) -> bool:
	if input.side_pressed == 0 or state == State.CROUCH:
		return false
	if state == State.DASH and input.side_pressed == -facing:
		return true
	return input.side_pressed == _last_side \
			and _ticks_since_side_held <= stats.sprint_double_tap_frames


## AIR: attack, special, double jump, or cut a ground jump short.
func _air_actions(input: FighterInput) -> void:
	if input.attack_pressed and _has_normals():
		_start_move(_pick_normal(input), input)
	elif input.special_pressed and _pick_special(input) != NO_MOVE:
		_start_move(_pick_special(input), input)
	elif input.jump_pressed and jumps_left > 0:
		velocity.y = -stats.double_jump_velocity
		velocity.x = input.move_x * stats.air_speed * speed_scale()
		jumps_left -= 1
		_fast_falling = false
		_can_short_hop = false
	elif input.shield_pressed and air_dodge_available:
		_start_air_dodge(input)
	elif _can_short_hop:
		if velocity.y >= 0.0:
			_can_short_hop = false
		elif not input.jump_held:
			velocity.y *= stats.short_hop_cut
			_can_short_hop = false


## SHIELD: jump out, dodge, or lower it; none of them during block stun.
func _shield_actions(input: FighterInput) -> void:
	if _block_stun > 0:
		_block_stun -= 1
	elif input.jump_pressed:
		_jump()
	elif _try_dodge(input):
		pass
	elif not input.shield_held:
		set_state(State.SHIELD_DROP)


## A side pressed rolls that way; down pressed spot dodges. True if a dodge started.
func _try_dodge(input: FighterInput) -> bool:
	if input.side_pressed != 0:
		_roll_direction = input.side_pressed
		set_state(State.ROLL)
		return true
	if input.down_pressed:
		set_state(State.SPOT_DODGE)
		return true
	return false


## Air dodge: a burst toward the held direction, or a stop in place with none.
func _start_air_dodge(input: FighterInput) -> void:
	air_dodge_available = false
	_fast_falling = false
	_can_short_hop = false
	var direction := Vector2(input.move_x, 0.0)
	if input.up_held:
		direction.y = -1.0
	elif input.down_held:
		direction.y = 1.0
	velocity = direction.normalized() * stats.air_dodge_speed
	set_state(State.AIR_DODGE)


## LEDGE: ledge jump, get up (up or toward the stage), or let go (down or away).
func _ledge_actions(input: FighterInput) -> void:
	if input.jump_pressed:
		_leave_ledge()
		velocity = Vector2(input.move_x * stats.air_speed * speed_scale(), -stats.jump_velocity)
		set_state(State.AIR)
	elif input.up_pressed or input.side_pressed == -ledge.side:
		set_state(State.LEDGE_CLIMB)
	elif input.down_pressed or input.side_pressed == ledge.side:
		_let_go()


func _leave_ledge() -> void:
	ledge = null
	_ledge_regrab_left = stats.ledge_regrab_frames


func _let_go() -> void:
	_leave_ledge()
	velocity = Vector2.ZERO
	set_state(State.AIR)


## Where the feet are while hanging from the ledge.
func hang_position() -> Vector2:
	var offset := stats.ledge_hang_offset * size_scale()
	return ledge.point + Vector2(offset.x * ledge.side, offset.y)


## Hanging: held below the corner. Climbing: up to the corner's height in the first half, then
## onto the stage, ending ledge_climb_inset in from the corner on the last frame.
func _hold_ledge() -> void:
	velocity = Vector2.ZERO
	var hang := hang_position()
	if state == State.LEDGE:
		global_position = hang
		return
	# This tick's frame of the climb (state_frame counts up at the end of the tick).
	var t := clampf(float(state_frame + 1) / stats.ledge_climb_frames, 0.0, 1.0)
	var top := Vector2(hang.x, ledge.point.y)
	var end := ledge.point + Vector2(-ledge.side * stats.ledge_climb_inset, 0.0)
	if t <= 0.5:
		global_position = hang.lerp(top, t * 2.0)
	else:
		global_position = top.lerp(end, (t - 0.5) * 2.0)


## Charge release, the up special's launch, and the abilities' own moves and phases.
func _special_phases(input: FighterInput) -> void:
	# The side special's turn window: B pressed a tick before the direction still fires that way.
	if move == &"side_special" and state_frame < stats.side_special_turn_frames:
		_turn_toward(input.move_x)
	match move:
		&"neutral_special_charge":
			var charge_frames := stats.moveset.neutral_special.charge_frames
			if not input.special_held or state_frame >= charge_frames:
				_release_punch(clampf(float(state_frame) / charge_frames, 0.0, 1.0))
			return
		&"up_special":
			var data := stats.moveset.up_special
			if not replaced(&"up_special") and state_frame == data.startup:
				velocity = Vector2(input.move_x * data.drift_speed, -data.launch_speed)
				launched = true
				return
	for a in abilities:
		if a.move_tick(input):
			return


## Shield health drains while shielding (breaking at 0) and regrows otherwise.
func _update_shield_health() -> void:
	if state == State.SHIELD:
		shield_health -= stats.shield_drain
		if shield_health <= 0.0:
			_break_shield()
	elif state != State.SHIELD_BREAK:
		shield_health = minf(shield_health + stats.shield_regen, stats.shield_max)


func _break_shield() -> void:
	shield_health = 0.0
	_block_stun = 0
	state = State.SHIELD_BREAK
	state_frame = 0
	_stun_frames = 0


## Stunned by an ability (docs/specs/fighter.md#shield): dizzy (SHIELD_BREAK) for `frames` ticks,
## whatever it was doing ends; its shield is left as it was.
func stun(frames: int) -> void:
	state = State.SHIELD_BREAK
	state_frame = 0
	_stun_frames = frames
	_block_stun = 0
	move = NO_MOVE
	_charged_punch = null
	launched = false
	_fast_falling = false
	_can_short_hop = false
	if ledge != null:
		# Lets go of a ledge, as after a hit.
		ledge = null
		_ledge_regrab_left = stats.ledge_regrab_frames


## Takes the ground modifiers for this tick and sets them back to 1.
func _take_ground_modifiers() -> void:
	_grip = ground_grip
	_ground_speed = ground_speed
	_ground_jump = ground_jump
	ground_grip = 1.0
	ground_speed = 1.0
	ground_jump = 1.0


func _jump() -> void:
	velocity.y = -stats.jump_velocity * _ground_jump
	_can_short_hop = true
	set_state(State.AIR)


## The normal attack for the held direction: up, then down, then sideways, else the jab; in the
## air the aerials, with sideways split into forward and back (facing doesn't turn in the air).
func _pick_normal(input: FighterInput) -> StringName:
	if state == State.AIR:
		if input.up_held:
			return &"up_air"
		if input.down_held:
			return &"down_air"
		if input.move_x != 0.0:
			return &"forward_air" if signf(input.move_x) == facing else &"back_air"
		return &"neutral_air"
	if input.up_held:
		return &"up_tilt"
	if input.down_held:
		return &"down_tilt"
	if input.move_x != 0.0:
		return &"side_tilt"
	return &"jab"


## The special for the held direction, or none when it can't be used now: the default rules, then
## each ability may pick another.
func _pick_special(input: FighterInput) -> StringName:
	var choice := NO_MOVE
	match special_direction(input):
		&"up_special":
			choice = &"up_special" if up_special_available else NO_MOVE
		&"down_special":
			choice = &"down_special_dive" if state == State.AIR else &"down_special"
		&"side_special":
			choice = &"side_special" if can_throw(&"side_special") else NO_MOVE
		_:
			choice = &"neutral_special_charge"
	for a in abilities:
		choice = a.pick_special(input, choice)
	return choice


func _start_move(move_name: StringName, input: FighterInput) -> void:
	var on_ground := state != State.AIR
	# A side move on the ground turns toward the held direction first; the side special does in the
	# air too, so it always fires where the player holds.
	if (on_ground and String(move_name).begins_with("side_")) or move_name == &"side_special":
		_turn_toward(input.move_x)
	if move_name == &"up_special":
		up_special_available = false
		launched = false
		_fast_falling = false
	for a in abilities:
		a.on_move_started(move_name)
	if input.down_held:
		_down_press_used = true  # This down aimed the move: it doesn't fast-fall.
	_move_airborne = not on_ground
	_can_short_hop = false
	_hit_victims.clear()
	move = move_name
	# Set directly: a move always starts at frame 1.
	state = State.ATTACK
	state_frame = 0


## Turns the charge into the punch: a copy of the punch's data with the charge's extra power.
func _release_punch(charge: float) -> void:
	for a in abilities:
		a.on_charge_released(charge)
	var punch := stats.moveset.neutral_special
	_charged_punch = punch.duplicate() as MoveData
	_charged_punch.damage = punch.damage + punch.charge_damage * charge
	_charged_punch.base_knockback = punch.base_knockback + punch.charge_knockback * charge
	_hit_victims.clear()
	move = &"neutral_special"
	state_frame = 0


func _turn_toward(move_x: float) -> void:
	if move_x != 0.0:
		facing = 1 if move_x > 0.0 else -1


## Steering, friction and gravity for the current state.
func _apply_movement(input: FighterInput) -> void:
	match state:
		State.AIR:
			_steer_air(input.move_x, stats.air_speed * speed_scale())
			_fall(input)
		State.ATTACK:
			_move_during_attack(input)
		State.HITSTUN:
			# No input. Moving up counts as airborne: on the tick a standing fighter is launched,
			# is_on_floor() is still true from the last move.
			if not is_on_floor() or velocity.y < 0.0:
				_steer(0.0, 0.0, 0.0, stats.hitstun_friction)
				_apply_gravity()
			else:
				_steer(0.0, 0.0, 0.0, stats.ground_friction * _grip)
		State.HELPLESS:
			_steer(input.move_x, stats.helpless_air_speed, stats.air_accel, stats.air_friction)
			_apply_gravity()
		State.ROLL:
			velocity.x = _roll_direction * stats.roll_speed
			if not _floor_ahead():
				velocity.x = 0.0
			if not is_on_floor():
				_apply_gravity()
		State.AIR_DODGE:
			velocity = velocity.move_toward(Vector2.ZERO, stats.air_dodge_friction * DELTA)
		State.DASH:
			_steer(facing, stats.dash_speed * speed_scale() * _ground_speed,
				stats.dash_accel * _grip, 0.0)
			if not is_on_floor():
				_apply_gravity()
		State.SPRINT:
			_steer(input.move_x, stats.sprint_speed * speed_scale() * _ground_speed,
				stats.ground_accel * _grip, stats.ground_friction * _grip)
			if not is_on_floor():
				_apply_gravity()
		State.CROUCH, State.SHIELD, State.SHIELD_DROP, State.SHIELD_BREAK, State.SPOT_DODGE, \
				State.TRIPPED:
			# No walking: slide to a stop.
			_steer(0.0, 0.0, 0.0, stats.ground_friction * _grip)
			if not is_on_floor():
				_apply_gravity()
		_:
			_steer(input.move_x, stats.run_speed * speed_scale() * _ground_speed,
				stats.ground_accel * _grip, stats.ground_friction * _grip)
			if not is_on_floor():
				_apply_gravity()


func _move_during_attack(input: FighterInput) -> void:
	var owner := _phase_owner(move)
	if owner != null and owner.phase_movement(move, input):
		return
	if move == &"down_special_dive":
		velocity = Vector2(0.0, stats.moveset.down_special.dive_speed)
	elif move == &"up_special" and launched:
		_steer(input.move_x, stats.moveset.up_special.drift_speed, stats.air_accel, stats.air_friction)
		_apply_gravity()
	elif is_on_floor() and velocity.y >= 0.0:
		# A move on the ground doesn't steer: slide to a stop.
		_steer(0.0, 0.0, 0.0, stats.ground_friction * _grip)
	elif move in NORMALS:
		_steer_air(input.move_x, stats.air_speed * speed_scale())
		_fall(input)
	else:
		_steer(input.move_x, stats.air_speed * speed_scale(), stats.air_accel, stats.air_friction)
		_apply_gravity()


## Moves horizontal speed toward `move_x × top_speed` at `accel`, or toward 0 at `friction`.
func _steer(move_x: float, top_speed: float, accel: float, friction: float) -> void:
	if move_x != 0.0:
		velocity.x = move_toward(velocity.x, move_x * top_speed, accel * DELTA)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * DELTA)


## Air steering: like _steer(), but already faster than `top_speed` in the held direction (a
## sprint jump) it only slows at air_friction, so the speed carries into the air.
func _steer_air(move_x: float, top_speed: float) -> void:
	if move_x != 0.0 and signf(move_x) == signf(velocity.x) and absf(velocity.x) > top_speed:
		velocity.x = move_toward(velocity.x, move_x * top_speed, stats.air_friction * DELTA)
	else:
		_steer(move_x, top_speed, stats.air_accel, stats.air_friction)


## Falling in AIR and during air attacks: down held once falling, or pressed while rising from a
## double jump, starts a fast fall once it has been held for more than fast_fall_delay ticks and
## no move used it (not on the tick of a drop-through); the fast fall then holds the fall at
## fast_fall_speed. Otherwise normal gravity.
func _fall(input: FighterInput) -> void:
	var dropping_now := _drop_through_frames_left == stats.drop_through_frames
	var down_ready := input.down_held and _down_hold_ticks > stats.fast_fall_delay \
			and not _down_press_used and not dropping_now
	if not _fast_falling and down_ready:
		if velocity.y >= 0.0 or (_down_pressed_in_double_jump_rise and _is_double_jump_rising()):
			_fast_falling = true
	if _fast_falling:
		velocity.y = stats.fast_fall_speed
	else:
		_apply_gravity()


## True if, after this tick's horizontal move, the fighter would still stand on something (a
## roll stops at the edge instead of rolling off).
func _floor_ahead() -> bool:
	var ahead := global_transform.translated(Vector2(velocity.x * DELTA, 0.0))
	return test_move(ahead, Vector2(0.0, 2.0))


func _apply_gravity() -> void:
	velocity.y = minf(velocity.y + stats.gravity * DELTA, stats.max_fall_speed)


## Rising into a sloped ceiling (the main platform's underside below a ledge) slides along it
## keeping the velocity from before the touch, so a recovery is guided out to the ledge; a flat
## ceiling (also touched at the same time) stops the rise as usual (docs/specs/fighter.md).
func _keep_rise_along_slopes(before_slide: Vector2) -> void:
	if before_slide.y >= 0.0 or not is_on_ceiling():
		return
	var sloped := false
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if normal.y <= 0.0:
			continue  # A floor or a straight wall.
		if absf(normal.x) < SLOPE_MIN_NORMAL_X:
			return  # A flat ceiling.
		sloped = true
	if sloped:
		velocity = before_slide


## Landing, walking off ledges and the specials' air rules, decided from where move_and_slide()
## left the fighter.
func _after_move(input: FighterInput) -> void:
	match state:
		State.AIR, State.HELPLESS, State.AIR_DODGE:
			if is_on_floor():
				_land(input)
		State.ATTACK:
			_after_move_in_attack(input)
		State.HITSTUN, State.TRIPPED:
			pass  # Lands on platforms like anyone, but stays stunned.
		State.IDLE, State.RUN, State.DASH, State.SPRINT, State.CROUCH:
			if not is_on_floor():
				# Walked off a ledge: the double jump is still there.
				set_state(State.AIR)


func _after_move_in_attack(input: FighterInput) -> void:
	if not is_on_floor():
		_move_airborne = true
		for a in abilities:
			if a.left_floor_in_move():
				return
		# Up special: helpless once the launch stops rising.
		if move == &"up_special" and launched and velocity.y >= 0.0:
			move = NO_MOVE
			set_state(State.HELPLESS)
		return
	for a in abilities:
		if a.on_floor_in_move(input):
			return
	if move == &"down_special_dive":
		# The dive lands into the burst, from its first frame.
		jumps_left = stats.max_air_jumps
		up_special_available = true
		_hit_victims.clear()
		move = &"down_special"
		state_frame = 0
	elif _move_airborne and (move in NORMALS or (move == &"up_special" and launched)):
		# A normal attack (or a launched up special) ends on landing: no landing lag.
		move = NO_MOVE
		_land(input)


func _land(input: FighterInput) -> void:
	_fast_falling = false
	jumps_left = stats.max_air_jumps
	up_special_available = true
	air_dodge_available = true
	_can_short_hop = false
	launched = false
	set_state(_free_state(input))


## Fall through the pass-through platform the fighter stands on.
func _drop_through() -> void:
	_drop_through_frames_left = stats.drop_through_frames
	set_state(State.AIR)


## Down pressed again within drop_double_tap_frames of the last press.
func _is_double_tap(input: FighterInput) -> bool:
	return input.down_pressed and _ticks_since_down_press <= stats.drop_double_tap_frames


func _count_down_drop_through() -> void:
	if _drop_through_frames_left > 0:
		_drop_through_frames_left -= 1


## Pass-through platforms are ignored for a while after dropping through one, and while falling
## with down held (in the air, during a move in the air, and while helpless). Runs before the move
## (so this tick's input counts) and after it (so the mask is right between ticks).
func _update_platform_collision(input: FighterInput) -> void:
	var airborne := state == State.AIR or state == State.HELPLESS or state == State.AIR_DODGE \
			or (state == State.ATTACK and not is_on_floor())
	var ignore := _drop_through_frames_left > 0 or (airborne and input.down_held)
	set_collision_mask_value(STAGE_PLATFORM_LAYER, not ignore)


## True if the fighter stands on a pass-through platform (not on solid ground).
func _is_on_pass_through_platform() -> bool:
	if not is_on_floor():
		return false
	# Look 1 px down, colliding with pass-through platforms only.
	var saved_mask := collision_mask
	collision_mask = 0
	set_collision_mask_value(STAGE_PLATFORM_LAYER, true)
	var platform_below := test_move(global_transform, Vector2(0, 1))
	collision_mask = saved_mask
	return platform_below


## Changes state (state_frame restarts unless it's the same state).
func set_state(new_state: State) -> void:
	if new_state != state:
		state = new_state
		state_frame = 0
