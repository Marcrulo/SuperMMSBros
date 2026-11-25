class_name MoustacheData
extends VineData
## Henrik's moustache lasso (docs/specs/characters/henrik.md#henrik--guitar): Sjippepigen's lasso
## (the vine numbers it inherits) drawn as two hairy moustache strands (the look numbers below).

## Where the two strands leave his face: the corners of his moustache (from the feet, facing right).
@export var strand_starts: PackedVector2Array
## How far each strand is pushed sideways at most, and over what length (px) it twists a full turn.
@export var wave_amplitude: float
@export var wave_length: float
## Each strand's hair line and its dark outline, px wide.
@export var strand_width: float
@export var outline_width: float
## A hair tuft every this many px along each strand, this long.
@export var hair_every: float
@export var hair_length: float
## The strands' brown (his beard's) and the tufts' lighter brown.
@export var hair: Color
@export var hair_light: Color


func create_ability() -> FighterAbility:
	return MoustacheAbility.new()
