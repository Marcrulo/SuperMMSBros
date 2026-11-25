class_name SunData
extends AbilityData
## Michael's little sun (docs/specs/characters/michael.md#michael-bech--little-sun): his up special
## (the move's own frames, no hitbox of its own, no lift). After `raise_frames` the sun is out until
## the move's startup ends; its heat aura (`heat_hit`: box from his feet and hit values) burns
## whoever touches it, each fighter again every `heat_interval` ticks. Each sun makes his sunburn
## (look only) one step redder, fully burnt after `burn_steps` suns; back to none at every spawn.

@export var raise_frames: int = 10
@export var heat_hit: MoveData
@export var heat_interval: int = 12
@export var burn_steps: int = 3


func create_ability() -> FighterAbility:
	return SunAbility.new()
