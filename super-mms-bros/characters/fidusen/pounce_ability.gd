class_name PounceAbility
extends FighterAbility
## Fidusen's pounce (docs/specs/characters/fidusen.md#fidusen--banana-book-vine), like a monkey
## flip: his side special crouches, then leaps forward in an arc (aimed at an opponent ahead, if
## any). While leaping, his grab box catches the first fighter it touches (through a shield): he
## clings to them (`pounce_cling`), strikes, and kicks off backward. Once per stay in the air.

const POUNCE := &"pounce"
const CLING := &"pounce_cling"
const DELTA := 1.0 / 60.0
## Ticks the strike drawing shows from the strike frame.
const STRIKE_DRAWING_TICKS := 6

## Used since he last stood on the floor or was hit.
var _used := false
## The pounce's frame he landed on after a miss, or -1.
var _landed_frame := -1
## The side held this tick (he turns toward it when the pounce starts).
var _held_x := 0.0
## The other fighters' centers that can be hit, as of the last step's end (to aim at).
var _targets: Array[Vector2] = []


func _numbers() -> PounceData:
	return data as PounceData


func _move_data() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [POUNCE, CLING]


func reset() -> void:
	_used = false
	_landed_frame = -1
	_targets.clear()


func before_tick(input: FighterInput) -> void:
	_held_x = input.move_x
	if fighter.is_on_floor() or fighter.state == Fighter.State.HITSTUN:
		_used = false


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot:
		return choice
	return Fighter.NO_MOVE if _used else POUNCE


## No projectile.
func replaces(move: StringName) -> bool:
	return move == slot


func on_move_started(move: StringName) -> void:
	if move == POUNCE:
		if _held_x != 0.0:
			fighter.facing = 1 if _held_x > 0.0 else -1
		_used = true
		_landed_frame = -1


func _in(phase: StringName) -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == phase


## Leaping (after the crouch, before landing).
func _leaping() -> bool:
	return _in(POUNCE) and fighter.state_frame > _move_data().startup and _landed_frame < 0 \
			and fighter.state_frame <= _move_data().startup + _numbers().leap_frames


func phase_data(move: StringName) -> MoveData:
	return _move_data() if move == POUNCE else null


func phase_finished(move: StringName) -> bool:
	var n := _numbers()
	if move == CLING:
		return fighter.state_frame >= n.cling_frames
	if _landed_frame >= 0:
		return fighter.state_frame >= _landed_frame + n.landing_frames
	return fighter.state_frame > _move_data().startup + n.leap_frames


func phase_movement(move: StringName, _input: FighterInput) -> bool:
	if move == CLING:
		return fighter.throwing != null  # Placed on the victim; after the strike, moves freely.
	var startup := _move_data().startup
	if fighter.state_frame < startup or _landed_frame >= 0:
		fighter.velocity = Vector2.ZERO
	elif fighter.state_frame == startup:
		fighter.velocity = Vector2(_leap_speed() * fighter.facing, -_numbers().leap_up)
	else:
		fighter.velocity.y += _numbers().leap_gravity * DELTA
	return true


## Forward speed of the leap: aimed at the nearest fighter ahead in range, else leap_speed.
func _leap_speed() -> float:
	var n := _numbers()
	var center := fighter.get_center()
	var best := INF
	for target in _targets:
		var ahead := (target.x - center.x) * fighter.facing
		if ahead > 0.0 and ahead <= n.aim_range and absf(target.y - center.y) <= n.aim_height:
			best = minf(best, ahead)
	if best == INF:
		return n.leap_speed
	return clampf(best / (n.leap_up / n.leap_gravity), n.min_speed, n.max_speed)


## Landing a missed leap: stops, crouched.
func on_floor_in_move(_input: FighterInput) -> bool:
	if not _in(POUNCE) or fighter.state_frame <= _move_data().startup:
		return false
	if _landed_frame < 0 and fighter.velocity.y >= 0.0:
		_landed_frame = fighter.state_frame
		fighter.velocity = Vector2.ZERO
	return _landed_frame >= 0


func is_grab_box() -> bool:
	return _in(POUNCE)


## Neither can be hit while he clings.
func can_be_hit() -> bool:
	return not _in(CLING)


func places_fighter() -> bool:
	return _in(CLING) and fighter.throwing != null


## Hanging on the held fighter's near side.
func place() -> void:
	var at := _numbers().cling_offset
	fighter.global_position = fighter.throwing.global_position + Vector2(at.x * fighter.facing, at.y)
	fighter.velocity = Vector2.ZERO


## Catches the first other fighter the grab box touches while leaping.
func resolve_contacts(match_: Match) -> void:
	if not _leaping():
		return
	var box := fighter.get_hitbox_rect()
	for victim in match_.get_fighters():
		if victim != fighter and victim.can_be_hit() and box.intersects(victim.get_hurtbox_rect()):
			fighter.throwing = victim
			fighter.throw_facing = fighter.facing
			fighter.move = CLING
			fighter.state_frame = 0
			victim.become_held(fighter)
			place()
			return


## Holds the caught fighter still; on the strike frame hits them and kicks off.
func advance_held(match_: Match) -> bool:
	if not _in(CLING):
		return false
	var victim := fighter.throwing
	if victim == null:
		return true
	var n := _numbers()
	if fighter.state_frame >= n.strike_frame:
		fighter.throwing = null
		victim.held_by = null
		victim.take_hit(n.strike_hit, fighter.facing, fighter.global_position.x)
		fighter.hit_dealt(victim)
		match_.fighter_hit.emit(victim.player_index)
		fighter.velocity = Vector2(n.kick_off.x * fighter.facing, n.kick_off.y)
	return true


## Remembers who could be aimed at next tick.
func end_step(match_: Match) -> void:
	_targets.clear()
	for other in match_.get_fighters():
		if other != fighter and other.can_be_hit():
			_targets.append(other.get_center())


# --- Presentation -----------------------------------------------------------------------------


func phase_animation(_move: StringName) -> String:
	return "side_special"


## His pounce.png strip (5 drawings): crouch, leap, cling, strike, kick off.
func strip(textures: Dictionary) -> Array:
	if not (_in(POUNCE) or _in(CLING)) or not textures.has("pounce"):
		return []
	return [textures["pounce"], fighter.facing, 5, pounce_drawing()]


## The drawing of the pounce strip to show now.
func pounce_drawing() -> int:
	var now := fighter.state_frame
	if _in(CLING):
		var strike := _numbers().strike_frame
		if now < strike:
			return 2
		return 3 if now < strike + STRIKE_DRAWING_TICKS else 4
	return 1 if _leaping() or (now > _move_data().startup and _landed_frame < 0) else 0


func sounds() -> Dictionary:
	return {"start": {POUNCE: &"jump"}}
