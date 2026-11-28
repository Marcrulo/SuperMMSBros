class_name SplashAbility
extends FighterAbility
## Trine's coffee splash (docs/specs/characters/trine.md#trine--coffee-splash): her up special
## becomes the phase `coffee_splash`, with the move's own frames and hitbox (the splash above her
## head). It replaces the jump boost: no launch, no HELPLESS. On the ground she slides to a stop,
## in the air she keeps falling and steering (the default movement during a special). Once per
## stay in the air, like the default up special.

const PHASE := &"coffee_splash"
## Her own strip (`fighter_coffee_splash.png`, 4 drawings; the shared up special has 3).
const STRIP := "coffee_splash"
const DRAWINGS := 4

# --- The splash's look (presentation only) ---
## Where the splash is, from her feet (game px, facing right): the hitbox's middle.
const SPLASH_AT := Vector2(12, -48)
## The top of her mug, flung overhead (game px from her feet, facing right): the stream starts
## there, and the splash rises from just above it to SPLASH_AT as it grows.
const MUG_TOP := Vector2(15, -35)
const COFFEE := Color8(92, 56, 34)
const CREST := Color8(150, 100, 62)
const OUTLINE := Color8(40, 24, 16)
## The crown's spikes: angle from straight up (radians) and full length (px).
const SPIKES: Array[Vector2] = [Vector2(-1.0, 7), Vector2(-0.5, 10), Vector2(0.0, 12),
	Vector2(0.5, 10), Vector2(1.0, 7)]
## The droplets after the splash: start speed (px per tick), and the gravity on them.
const DROPS: Array[Vector2] = [Vector2(-1.6, -1.4), Vector2(-1.1, -2.0), Vector2(-0.6, -2.5),
	Vector2(-0.2, -2.8), Vector2(0.25, -2.7), Vector2(0.7, -2.4), Vector2(1.15, -1.9),
	Vector2(1.6, -1.3)]
const DROP_GRAVITY := 0.25


func _move() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [PHASE]


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot:
		return choice
	return PHASE if fighter.up_special_available else Fighter.NO_MOVE


func replaces(move: StringName) -> bool:
	return move == slot


## Who this splash has already set burning.
var _burned: Array[int] = []


func on_move_started(move: StringName) -> void:
	if move == PHASE:
		fighter.up_special_available = false  # Once per stay in the air.
		_burned.clear()


## Everyone the splash hit this tick starts burning (the hit itself is the move's own).
func end_step(match_: Match) -> void:
	var burn := (data as SplashData).burn
	if fighter.move != PHASE or burn == null:
		return
	for other in match_.get_fighters():
		if other != fighter and fighter.has_hit(other.player_index) \
				and not other.player_index in _burned:
			_burned.append(other.player_index)
			Burn.ignite(match_, fighter.player_index, other, burn)


func move_tick(_input: FighterInput) -> bool:
	return fighter.move == PHASE


## The move's own frames and hit.
func phase_data(_move_name: StringName) -> MoveData:
	return _move()


func phase_finished(_move_name: StringName) -> bool:
	return fighter.state_frame >= _move().total_frames()


# --- Presentation (only reads) ----------------------------------------------------------------


func phase_animation(_move_name: StringName) -> String:
	return String(slot)


func _splashing() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == PHASE


func drawing(animation: String, frame: int) -> int:
	if not _splashing() or animation != String(slot):
		return frame
	return mini(splash_frame(fighter.state_frame), 2)  # The shared strip, if hers is missing.


## Her own 4-drawing strip.
func strip(textures: Dictionary) -> Array:
	if not _splashing() or not textures.has(STRIP):
		return []
	var own := FighterVisuals.strip_for(textures, STRIP, fighter.facing)
	return [own[0], own[1], DRAWINGS, splash_frame(fighter.state_frame)]


## Which drawing of her strip shows `ticks` ticks into the splash: the windup (0) to frame 8, the
## fling (1) to 11, the mug upside down (2) to 18, then the arm coming down (3).
static func splash_frame(ticks: int) -> int:
	if ticks <= 8:
		return 0
	if ticks <= 11:
		return 1
	if ticks <= 18:
		return 2
	return 3


## The splash over her head while the hit is out, then the droplets falling from it.
func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if not _splashing():
		return
	var move := _move()
	var t := fighter.state_frame - move.startup
	if t < 1:
		return
	var at := Vector2(SPLASH_AT.x * fighter.facing, SPLASH_AT.y)
	if t <= move.active:
		var grow := t / float(move.active)
		_draw_burst(visuals, at, grow, true)
		_draw_burst(visuals, at, grow, false)
	var age := t - move.active
	if age >= 1:
		_draw_drops(visuals, at, age, 1.0 - age / float(move.recovery + 1))


## A stream of coffee up from her mug into a round blob with a crown of spikes, each ending in a
## droplet, `grow` 0…1 of the way to its full size. `outline`: the dark pass, 1 px bigger all
## round (drawn first).
func _draw_burst(visuals: FighterVisuals, at: Vector2, grow: float, outline: bool) -> void:
	var pad := 1.0 if outline else 0.0
	var w := lerpf(6.0, 20.0, grow)
	var h := lerpf(4.0, 9.0, grow)
	var mug := Vector2(MUG_TOP.x * fighter.facing, MUG_TOP.y)
	at = (mug + Vector2(0, -4)).lerp(at, sqrt(grow))
	# The stream from the mug up into it.
	var steps := ceili(mug.distance_to(at))
	for i in steps + 1:
		var p := mug.lerp(at, i / float(maxi(steps, 1)))
		_box(visuals, Rect2(p - Vector2(1, 1), Vector2(2, 2)).grow(pad),
			OUTLINE if outline else COFFEE)
	# The crown's spikes, each ending in a droplet.
	for spike in SPIKES:
		var dir := Vector2(sin(spike.x) * fighter.facing, -cos(spike.x))
		var length := spike.y * grow
		for i in int(length):
			var p := at + dir * (h / 2.0 + i)
			_box(visuals, Rect2(p - Vector2(1, 1), Vector2(2, 2)).grow(pad),
				OUTLINE if outline else COFFEE)
		var tip := at + dir * (h / 2.0 + length)
		_box(visuals, Rect2(tip - Vector2(1.5, 1.5), Vector2(3, 3)).grow(pad),
			OUTLINE if outline else CREST)
	# The round blob, row by row (its top third lighter).
	for row in int(h):
		var y := row - h / 2.0 + 0.5
		var half := w / 2.0 * sqrt(maxf(0.0, 1.0 - pow(y / (h / 2.0), 2.0)))
		var color := OUTLINE if outline else (CREST if row < h / 3.0 else COFFEE)
		_box(visuals, Rect2(at.x - half, at.y + y - 0.5, half * 2.0, 1.0).grow(pad), color)


## The droplets `age` ticks after they left the splash, at `alpha`.
func _draw_drops(visuals: FighterVisuals, at: Vector2, age: int, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var fade := Color(1, 1, 1, alpha)
	for v in DROPS:
		var p := at + Vector2(v.x * fighter.facing * age,
			v.y * age + DROP_GRAVITY * age * age / 2.0)
		_box(visuals, Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), OUTLINE * fade)
		_box(visuals, Rect2(p - Vector2(1, 1), Vector2(2, 2)), COFFEE * fade)
		_box(visuals, Rect2(p - Vector2(1, 1), Vector2(1, 1)), CREST * fade)


## A rectangle given in game px from her feet, drawn at her size.
func _box(visuals: FighterVisuals, r: Rect2, color: Color) -> void:
	var s := fighter.size_scale()
	visuals.draw_rect(Rect2(r.position * s, r.size * s), color)
