class_name HolyFireAbility
extends FighterAbility
## Stig's holy fire (docs/specs/characters/stig.md#side-special--holy-fire), like Din's Fire: his
## side special (the default move's start: turning first) sends a HolyFire ball ahead on its last
## startup frame instead of the default projectile, and he goes on praying (phase `holy_fire`)
## while it flies: K held keeps it going, up/down steer it, letting go sets it off. He's free
## `recovery_ticks` after it explodes; anything that ends his prayer first makes it fizzle out.

const PHASE := &"holy_fire"
## His praying strip (fighter_pray.png, 3 drawings: hands coming together, folded, breathing).
const STRIP := "pray"
const DRAWINGS := 3
## Ticks of the cast drawn with his hands coming together; then folded/breathing every 14 ticks.
const HANDS_TICKS := 6
const BREATH_TICKS := 14
## The halo behind his head while he prays (as on the character select) and its fade in.
const HALO_AT := Vector2(1, -25)
const HALO_RADIUS := 11.0
const HALO_FADE_TICKS := 10

## His ball (or its explosion) while it's in the match.
var _fire: HolyFire = null
## True on the tick the ball is to be added (spawn_entities adds it).
var _spawn_now: bool = false
## Ticks of praying since the ball exploded or went (his recovery).
var _after: int = 0
## True once he used it in this stay in the air.
var _air_used: bool = false


func _numbers() -> HolyFireData:
	return data as HolyFireData


func _move() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [PHASE]


func replaces(move: StringName) -> bool:
	return move == slot


func reset() -> void:
	_fire = null
	_spawn_now = false
	_after = 0
	_air_used = false


## True while his ball or its explosion is in the match.
func fire_out() -> bool:
	return is_instance_valid(_fire) and not _fire.removed


## True while he's praying with the ball out (if this ends, the ball fizzles).
func is_casting() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == PHASE


## Side+B does nothing while his fire is out, nor a second time in one stay in the air.
func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot:
		return choice
	if fire_out() or (_air_used and not fighter.is_on_floor()):
		return Fighter.NO_MOVE
	return choice


## Landing, being hit or hanging from a ledge allows it again in the air.
func before_tick(_input: FighterInput) -> void:
	if fighter.is_on_floor() or fighter.state in [Fighter.State.HITSTUN, Fighter.State.LEDGE]:
		_air_used = false


func on_move_started(move: StringName) -> void:
	if move == slot and not fighter.is_on_floor():
		_air_used = true


## The cast's last startup frame switches to praying (the ball is added this step); while praying
## his K and up/down go to the ball, and his recovery counts from its explosion.
func move_tick(input: FighterInput) -> bool:
	# (state_frame counts from 0: frame `startup` is state_frame startup − 1.)
	if fighter.move == slot and fighter.state_frame == _move().startup - 1:
		fighter.move = PHASE
		fighter.state_frame = 0
		_after = 0
		_spawn_now = true
		return true
	if fighter.move != PHASE:
		return false
	if fire_out() and not _fire.exploded:
		_fire.hold = input.special_held
		_fire.steer = (1 if input.down_held else 0) - (1 if input.up_held else 0)
		if input.down_held:
			fighter.use_down_press()  # Steering down doesn't fast-fall him once he's free.
	else:
		_after += 1
	return true


func phase_finished(_move_name: StringName) -> bool:
	return _after >= _numbers().recovery_ticks


## The move's own frames (no hitbox).
func phase_data(_move_name: StringName) -> MoveData:
	return _move()


## Standing still; in the air sinking slowly.
func phase_movement(_move_name: StringName, _input: FighterInput) -> bool:
	var friction := fighter.stats.ground_friction if fighter.is_on_floor() \
			else fighter.stats.air_friction
	fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, friction * Fighter.DELTA)
	fighter.velocity.y = minf(fighter.velocity.y + fighter.stats.gravity * Fighter.DELTA,
			_numbers().air_fall_speed)
	return true


## He keeps praying through landing or sinking off an edge.
func left_floor_in_move() -> bool:
	return fighter.move == PHASE


func on_floor_in_move(_input: FighterInput) -> bool:
	return fighter.move == PHASE


func spawn_entities(match_: Match) -> void:
	if not _spawn_now:
		return
	_spawn_now = false
	var h := _numbers()
	var at := fighter.global_position + Vector2(h.spawn_at.x * fighter.facing, h.spawn_at.y)
	_fire = HolyFire.new()
	match_.add_entity(_fire)
	_fire.setup(fighter.player_index, self, at, Vector2(fighter.facing * h.ball_speed, 0.0))


## The explosion's hit after `ticks` ticks of flight: weak → strong in proportion up to max_ticks.
func explosion_hit(ticks: int) -> MoveData:
	var h := _numbers()
	var t := clampf(float(ticks) / h.max_ticks, 0.0, 1.0)
	var hit := h.weak.duplicate() as MoveData
	hit.damage = lerpf(h.weak.damage, h.strong.damage, t)
	hit.base_knockback = lerpf(h.weak.base_knockback, h.strong.base_knockback, t)
	hit.knockback_growth = lerpf(h.weak.knockback_growth, h.strong.knockback_growth, t)
	return hit


# --- Presentation (only reads) ----------------------------------------------------------------


func _praying() -> bool:
	return fighter.state == Fighter.State.ATTACK and (fighter.move == slot or fighter.move == PHASE)


## Ticks since he started the cast.
func _pray_ticks() -> int:
	return fighter.state_frame + (_move().startup if fighter.move == PHASE else 0)


func phase_animation(_move_name: StringName) -> String:
	return String(slot)


## His praying strip through the cast and the prayer.
func strip(textures: Dictionary) -> Array:
	if not _praying() or not textures.has(STRIP):
		return []
	var ticks := _pray_ticks()
	var drawing := 0 if ticks < HANDS_TICKS else 1 + (ticks - HANDS_TICKS) / BREATH_TICKS % 2
	var own := FighterVisuals.strip_for(textures, STRIP, fighter.facing)
	return [own[0], own[1], DRAWINGS, drawing]


## How strongly the halo glows now, 0…1: fading in as his hands come together, gently pulsing.
func halo_glow() -> float:
	if not _praying():
		return 0.0
	var ticks := _pray_ticks()
	var fade := clampf((ticks - HANDS_TICKS + 1) / float(HALO_FADE_TICKS), 0.0, 1.0)
	return fade * (0.85 + 0.15 * sin(ticks * 0.15))


func draw_behind(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	var strength := halo_glow()
	if strength > 0.0:
		HaloSelectExtra.draw_halo(visuals, Vector2(HALO_AT.x * fighter.facing, HALO_AT.y),
				HALO_RADIUS, strength)
