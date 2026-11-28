class_name BookData
extends AbilityData
## Fidusen's book throw (docs/specs/characters/fidusen.md#fidusen--banana-book-vine): the tuning
## that isn't in the neutral special's own MoveData (the book's speed, lifetime, size, damage and
## knockback are that move's values; it leaves from the move's hitbox_center on frame `startup`).

## The throw's angle above straight ahead (degrees).
@export var angle_deg: float
## How fast the book falls faster (px/s²).
@export var gravity: float


func create_ability() -> FighterAbility:
	return BookAbility.new()
