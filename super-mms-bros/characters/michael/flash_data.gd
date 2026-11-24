class_name FlashData
extends AbilityData
## Michael's camera flash (docs/specs/characters/michael.md#michael-bech--camera-flash): his down
## special. Its frames, hitbox and hit are the move's own fields; this data adds the daze.

## How long a fighter the flash hits is dazed (the shared stun), in ticks.
@export var stun_frames: int = 60
## After a daze, how long the flash can't daze that fighter again (it still hits), in ticks.
@export var stun_immunity_frames: int = 180


func create_ability() -> FighterAbility:
	return FlashAbility.new()
