class_name FighterSnapshot
extends RefCounted
## A plain read-only copy of one fighter, taken by Match.get_state()
## (docs/specs/architecture.md#game-state-snapshot). Holds no node references.

var index: int = 0
var character_id: String = ""
var position := Vector2.ZERO
var velocity := Vector2.ZERO
var facing: int = 1
var state: Fighter.State = Fighter.State.IDLE
## The move in progress (Fighter.NO_MOVE if none).
var move: StringName = &""
var state_frame: int = 0
var on_floor: bool = false
var jumps_left: int = 0
var up_special_available: bool = true
var air_dodge_available: bool = true
var percent: float = 0.0
var shield_health: float = 0.0
var shield_max: float = 1.0
var stocks: int = 0
var invulnerable_frames: int = 0
var intangible: bool = false
## Ticks of hitstun left (0 when not in HITSTUN).
var hitstun_frames: int = 0
var has_projectile: bool = false
## Its size (an ability can grow or shrink it; 1 = normal).
var size_scale: float = 1.0
## Being held (thrown, reeled) by the other fighter / holding someone.
var held: bool = false
var holding: bool = false


static func of(fighter: Fighter) -> FighterSnapshot:
	var s := FighterSnapshot.new()
	s.index = fighter.player_index
	s.character_id = fighter.character_id
	s.position = fighter.global_position
	s.velocity = fighter.velocity
	s.facing = fighter.facing
	s.state = fighter.state
	s.move = fighter.move
	s.state_frame = fighter.state_frame
	s.on_floor = fighter.is_on_floor()
	s.jumps_left = fighter.jumps_left
	s.up_special_available = fighter.up_special_available
	s.air_dodge_available = fighter.air_dodge_available
	s.percent = fighter.percent
	s.shield_health = fighter.shield_health
	s.shield_max = fighter.stats.shield_max if fighter.stats != null else 1.0
	s.stocks = fighter.stocks
	s.invulnerable_frames = fighter.invulnerable_frames
	s.intangible = fighter.is_intangible()
	s.hitstun_frames = fighter.hitstun_frames_left()
	s.has_projectile = fighter.has_projectile
	s.size_scale = fighter.size_scale()
	s.held = fighter.held_by != null
	s.holding = fighter.throwing != null
	return s
