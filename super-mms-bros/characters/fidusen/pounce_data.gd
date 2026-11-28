class_name PounceData
extends AbilityData
## Fidusen's pounce (docs/specs/characters/fidusen.md#fidusen--banana-book-vine): the side
## special's crouch is its MoveData's `startup`, its grab box that move's hitbox; the rest is here.

## The leap's upward speed (px/s) and its own gravity (px/s²).
@export var leap_up: float
@export var leap_gravity: float
## Forward speed with no one to aim at (px/s).
@export var leap_speed: float
## Forward speed when aimed at someone: enough to reach their center at the top of the arc,
## kept between these (px/s).
@export var min_speed: float
@export var max_speed: float
## Someone is aimed at if their center is at most this far ahead (px)…
@export var aim_range: float
## …and at most this far above or below his center (px).
@export var aim_height: float = 80.0
## Ticks of leaping (from the leap's frame) during which the grab box catches; after them, still
## in the air, the move ends.
@export var leap_frames: int
## Ticks he stays crouched after landing a missed leap.
@export var landing_frames: int
## Frames of the cling; the strike lands on frame `strike_frame`.
@export var cling_frames: int
@export var strike_frame: int
## Where his feet hang while clinging, from the held fighter's feet (x toward the side he faces).
@export var cling_offset: Vector2 = Vector2(-8, -10)
## His speed kicking off after the strike (x toward the side he faces: negative = backward).
@export var kick_off: Vector2 = Vector2(-110, -200)
## The strike (launched the way he faces).
@export var strike_hit: MoveData


func create_ability() -> FighterAbility:
	return PounceAbility.new()
