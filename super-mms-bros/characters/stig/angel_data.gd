class_name AngelData
extends AbilityData
## Stig's angel form up special (docs/specs/characters/stig.md#up-special--angel-form): after the
## move's startup (transforming, hanging still) he flies freely in the held direction, then has a
## cooldown.

## Ticks of flight.
@export var flight_ticks: int
## Flying speed (px/s) and how fast his velocity turns toward it (px/s²).
@export var fly_speed: float
@export var fly_accel: float
## Ticks from the start of the move before up special can be used again.
@export var cooldown_ticks: int


func create_ability() -> FighterAbility:
	return AngelAbility.new()
