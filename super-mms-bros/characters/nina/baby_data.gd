class_name BabyData
extends AbilityData
## Nina's baby launch (docs/specs/characters/nina.md#up-special--baby-launch): the tuning that isn't
## in the up special's own MoveData (the baby's size, hit, start point and speed are that move's).

## How fast the falling baby speeds up (px/s²).
@export var gravity: float
## Ticks it lies crying on the floor before it's gone (it fades over the last FADE_TICKS).
@export var cry_ticks: int


func create_ability() -> FighterAbility:
	return BabyAbility.new()
