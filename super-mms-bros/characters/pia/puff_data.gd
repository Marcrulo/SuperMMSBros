class_name PuffData
extends AbilityData
## Pia puffs herself up on every air jump (docs/specs/characters/pia.md#movement--a-balloon-floaty-with-many-jumps;
## presentation only): her balloon drawing inflates for `inflate_ticks` ticks from the jump, stays
## round while she rises and deflates for `deflate_ticks` ticks once she starts falling.

@export var inflate_ticks: int
@export var deflate_ticks: int
## Her weight while puffed up (a factor on her stats' weight): a balloon is launched further.
@export var puffed_weight: float = 0.6


func create_ability() -> FighterAbility:
	return PuffAbility.new()
