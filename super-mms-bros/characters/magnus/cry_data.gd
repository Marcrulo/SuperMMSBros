class_name CryData
extends AbilityData
## Magnus's crying (docs/specs/characters/magnus.md#neutral-special--crying-water): the tuning
## that isn't in the neutral special's own MoveData (a tear's size, hit, sideways speed and
## lifetime are that move's values).

## How many pairs of tears one use sheds.
@export var pairs: int
## Ticks between two pairs.
@export var interval: int
## A tear's starting speed upward (px/s).
@export var rise_speed: float
## How fast a tear falls faster (px/s²).
@export var gravity: float
## Where the tears leave: [front eye, back eye], game px from his feet, facing right.
@export var eyes: PackedVector2Array


func create_ability() -> FighterAbility:
	return CryAbility.new()
