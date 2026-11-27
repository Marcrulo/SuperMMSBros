class_name HolyFireData
extends AbilityData
## Stig's holy fire side special (docs/specs/characters/stig.md#side-special--holy-fire): he prays
## and sends a ball of light ahead, steers it with up/down and sets it off by letting go of K; the
## longer it flew, the stronger the explosion.

## Where the ball appears (px from his feet, facing right), and its size.
@export var spawn_at: Vector2
@export var ball_size: Vector2
## Its forward speed, the vertical speed up/down steer toward, and how fast that changes (px/s, px/s²).
@export var ball_speed: float
@export var steer_speed: float
@export var steer_accel: float
## It flies at least min_ticks (a tap) and explodes by itself at max_ticks.
@export var min_ticks: int
@export var max_ticks: int
## How long the explosion's hitbox is out, and how long he keeps praying after it goes off.
@export var explosion_ticks: int
@export var recovery_ticks: int
## In the air he sinks at most this fast (px/s) while praying.
@export var air_fall_speed: float
## The explosion after 0 ticks of flight and after max_ticks; in between in proportion (damage,
## base knockback, growth). Size and angle are the weak one's.
@export var weak: MoveData
@export var strong: MoveData


func create_ability() -> FighterAbility:
	return HolyFireAbility.new()
