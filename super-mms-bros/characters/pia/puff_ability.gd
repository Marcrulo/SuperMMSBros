class_name PuffAbility
extends FighterAbility
## Pia puffs herself up like a balloon on every air jump
## (docs/specs/characters/pia.md#movement--a-balloon-floaty-with-many-jumps). Only what she looks
## like: it counts the ticks since her last air jump and gives the `puff` strip. While puffed up
## she is lighter (`puffed_weight`); her hurtbox stays the usual one.

const STRIP := "puff"
const DRAWINGS := 3
const INFLATING := 0
const ROUND := 1
const DEFLATING := 2

## Ticks since her last air jump (0 on its tick); -1 = not puffed up.
var _puff_tick: int = -1
## Ticks since she started falling from it; -1 = still rising.
var _fall_tick: int = -1
## Her air jumps left at the start of this tick.
var _jumps_before: int = 0


func _numbers() -> PuffData:
	return data as PuffData


func reset() -> void:
	_puff_tick = -1
	_fall_tick = -1


func before_tick(_input: FighterInput) -> void:
	_jumps_before = fighter.jumps_left


func after_tick(_input: FighterInput) -> void:
	if fighter.state != Fighter.State.AIR:
		_puff_tick = -1  # An attack, a dodge, a hit, landing, the ledge.
		return
	if fighter.jumps_left < _jumps_before:
		_puff_tick = 0  # An air jump: puffing up (again).
		_fall_tick = -1
		return
	if _puff_tick < 0:
		return
	_puff_tick += 1
	if fighter.velocity.y >= 0.0:
		_fall_tick += 1
		if _fall_tick >= _numbers().deflate_ticks:
			_puff_tick = -1


func weight_scale() -> float:
	return _numbers().puffed_weight if drawing_now() != -1 else 1.0


## The balloon drawing to show now (INFLATING, ROUND, DEFLATING), or -1 for her usual drawings.
func drawing_now() -> int:
	if _puff_tick < 0 or fighter.state != Fighter.State.AIR:
		return -1
	if _fall_tick >= 0:
		return DEFLATING
	if _puff_tick < _numbers().inflate_ticks:
		return INFLATING
	return ROUND


func strip(textures: Dictionary) -> Array:
	var drawing := drawing_now()
	if drawing < 0 or not textures.has(STRIP):
		return []
	var own := FighterVisuals.strip_for(textures, STRIP, fighter.facing)
	return [own[0], own[1], DRAWINGS, drawing]
