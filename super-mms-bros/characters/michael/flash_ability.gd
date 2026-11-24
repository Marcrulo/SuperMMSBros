class_name FlashAbility
extends FighterAbility
## Michael's camera flash (docs/specs/characters/michael.md#michael-bech--camera-flash): his down
## special becomes the phase `camera_flash`, with the move's own frames and hitbox (a column
## rising from his phone, held low in front of him), on the ground or in the air (no dive). A fighter it hits is dazed
## (Fighter.stun()), unless the flash dazed it less than `stun_immunity_frames` ago. The Match
## applies the hit as for any move; at the end of the step (end_step) the flash dazes whoever it
## hit that step and didn't block.

const PHASE := &"camera_flash"
## His own strip (`fighter_camera_flash.png`).
const STRIP := "camera_flash"
const DRAWINGS := 5

# --- The flash's look (presentation only) ---
## The phone's flash, from his feet (game px, facing right) in the flash drawing.
const FLASH_AT := Vector2(13.1, -2.6)
## How long the starburst and the light wedge last, from the first active frame.
const FLASH_TICKS := 8
const RAYS := 8
const RAY_LENGTH := 14.0
const LIGHT := Color(1.0, 1.0, 0.96)

## Ticks left before the flash can daze each fighter again, by player index.
var _immune: Dictionary[int, int] = {}
## Who this flash's hit has been dealt with (dazed or not), by player index.
var _handled: Array[int] = []


func _numbers() -> FlashData:
	return data as FlashData


func _move() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [PHASE]


func reset() -> void:
	_immune.clear()
	_handled.clear()


func on_move_started(move: StringName) -> void:
	if move == PHASE:
		_handled.clear()


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	return PHASE if Fighter.special_direction(input) == slot else choice


func replaces(move: StringName) -> bool:
	return move == slot


func move_tick(_input: FighterInput) -> bool:
	return fighter.move == PHASE


## The move's own frames and hit.
func phase_data(_move_name: StringName) -> MoveData:
	return _move()


func phase_finished(_move_name: StringName) -> bool:
	return fighter.state_frame >= _move().total_frames()


## True when the flash may daze `victim` now.
func can_daze(victim: Fighter) -> bool:
	return _immune.get(victim.player_index, 0) <= 0


## The timers count down, then everyone the flash hit this step (in hitstun: not blocked) is dazed.
func end_step(match_: Match) -> void:
	for index: int in _immune.keys():
		_immune[index] -= 1
		if _immune[index] <= 0:
			_immune.erase(index)
	if fighter.state != Fighter.State.ATTACK or fighter.move != PHASE:
		return
	for victim in match_.get_fighters():
		var index := victim.player_index
		if victim == fighter or index in _handled or not fighter.has_hit(index):
			continue
		_handled.append(index)
		if victim.state == Fighter.State.HITSTUN and can_daze(victim):
			victim.stun(_numbers().stun_frames)
			_immune[index] = _numbers().stun_immunity_frames


# --- Presentation (only reads) ----------------------------------------------------------------


func phase_animation(_move_name: StringName) -> String:
	return String(slot)


func _flashing() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == PHASE


## Which drawing of his strip shows `ticks` ticks into the move: crouching down (0) to frame 6,
## aiming (1) to 12, the flash (2) to 16, aiming (3) to 28, then standing up (4).
static func flash_drawing(ticks: int) -> int:
	if ticks <= 6:
		return 0
	if ticks <= 12:
		return 1
	if ticks <= 16:
		return 2
	if ticks <= 28:
		return 3
	return 4


func drawing(animation: String, frame: int) -> int:
	if not _flashing() or animation != String(slot):
		return frame
	return mini(flash_drawing(fighter.state_frame), 4)


## His own 5-drawing strip.
func strip(textures: Dictionary) -> Array:
	if not _flashing() or not textures.has(STRIP):
		return []
	var own := FighterVisuals.strip_for(textures, STRIP, fighter.facing)
	return [own[0], own[1], DRAWINGS, flash_drawing(fighter.state_frame)]


## From the first active frame: a white starburst at the phone that shrinks, and a pale cone of
## light from it up to the hitbox's top, both fading out over FLASH_TICKS.
func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if not _flashing():
		return
	draw_flash(visuals, fighter.state_frame - _move().startup, _move(), fighter.facing,
		fighter.size_scale())


## The flash `t` ticks after the move's startup (1 = its first active frame; nothing outside
## 1…FLASH_TICKS), from his feet, facing `facing`, at size `s`.
static func draw_flash(canvas: CanvasItem, t: int, move: MoveData, facing: int, s: float) -> void:
	if t < 1 or t > FLASH_TICKS:
		return
	var fade := 1.0 - (t - 1) / float(FLASH_TICKS)
	var at := Vector2(FLASH_AT.x * facing, FLASH_AT.y) * s
	# The cone: from the phone up to the hitbox's top corners.
	var box := Rect2(move.hitbox_center - move.hitbox_size / 2.0, move.hitbox_size)
	var corners := [box.position, Vector2(box.end.x, box.position.y)]
	var wedge := PackedVector2Array([at])
	for c: Vector2 in corners:
		wedge.append(Vector2(c.x * facing, c.y) * s)
	canvas.draw_colored_polygon(wedge, Color(LIGHT, 0.35 * fade))
	# The starburst.
	var length := RAY_LENGTH * fade * s
	for i in RAYS:
		var a := TAU * i / RAYS
		var ray := Vector2(cos(a), sin(a)) * length * (1.0 if i % 2 == 0 else 0.55)
		canvas.draw_line(at, at + ray, Color(LIGHT, fade), 2.0 if i % 2 == 0 else 1.0)
	canvas.draw_circle(at, 3.0 * s * maxf(fade, 0.4), Color(LIGHT, fade))
