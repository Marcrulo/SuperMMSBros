class_name AngelAbility
extends FighterAbility
## Stig's angel form (docs/specs/characters/stig.md#up-special--angel-form): his up special becomes
## the phase `angel_transform` (the move's startup, hanging still) and then `angel_flight`: no
## gravity, flying toward the held direction (any of 8) for `flight_ticks`. Then in the air he's
## the launched up special (turning HELPLESS as usual), on the floor simply free. Up special can't
## be used again for `cooldown_ticks` from the start. Drawn as a big angel instead of himself.

const TRANSFORM := &"angel_transform"
const PHASE := &"angel_flight"
## The angel's strip (angel.png): drawings, ticks per drawing, frame size (px) and where its
## middle is drawn (his body's middle, px from the feet).
const STRIP := "angel"
const DRAWINGS := 8
const DRAWING_TICKS := 4
const FRAME := 128
const CENTER := Vector2(0, -24)
## The puff when he turns back (ticks), and the flash colors.
const POOF_TICKS := 10
const FLASH := Color8(255, 255, 236)
## Drawn above the platforms' front edges (z 1) while he's the angel.
const ANGEL_Z := 2
const GLOW := Color8(255, 220, 120)

## Ticks before up special can be used again.
var _cooldown: int = 0
## Presentation: was he the angel last tick, and ticks left of the puff after turning back.
var _was_angel: bool = false
var _poof: int = 0

## An empty picture shown instead of his own drawing while he's the angel.
static var _blank: ImageTexture = null


func _numbers() -> AngelData:
	return data as AngelData


func _move() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [TRANSFORM, PHASE]


func replaces(move: StringName) -> bool:
	return move == slot


func reset() -> void:
	_cooldown = 0
	_was_angel = false
	_poof = 0


## True while up special can't be used again yet.
func cooling_down() -> bool:
	return _cooldown > 0


## True while he's transforming or flying.
func is_angel() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move in [TRANSFORM, PHASE]


## Up+B (when the default rules allow it: once per air stay) transforms, unless cooling down.
func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot or choice != slot:
		return choice
	return Fighter.NO_MOVE if cooling_down() else TRANSFORM


func on_move_started(move: StringName) -> void:
	if move == TRANSFORM:
		fighter.up_special_available = false
		fighter.launched = false
		_cooldown = _numbers().cooldown_ticks


## The transformation, then the flight; when it's over in the air, the launched up special.
func move_tick(_input: FighterInput) -> bool:
	if fighter.move == TRANSFORM:
		if fighter.state_frame >= _move().startup:
			fighter.move = PHASE
			fighter.state_frame = 0
		return true
	if fighter.move == PHASE:
		if fighter.state_frame >= _numbers().flight_ticks:
			fighter.move = slot
			fighter.launched = true
		return true
	return false


## Over on the floor: simply free.
func phase_finished(move_name: StringName) -> bool:
	return move_name == PHASE and fighter.state_frame >= _numbers().flight_ticks \
			and fighter.is_on_floor()


## The up special's own frames (no hitbox).
func phase_data(_move_name: StringName) -> MoveData:
	return _move()


## Hanging still while transforming; flying toward the held direction (no gravity).
func phase_movement(move_name: StringName, input: FighterInput) -> bool:
	if move_name == TRANSFORM:
		fighter.velocity = Vector2.ZERO
		return true
	var a := _numbers()
	var dir := Vector2(signf(input.move_x),
			(1.0 if input.down_held else 0.0) - (1.0 if input.up_held else 0.0))
	fighter.velocity = fighter.velocity.move_toward(dir.normalized() * a.fly_speed,
			a.fly_accel * Fighter.DELTA)
	return true


## Floors don't end it: he flies on.
func left_floor_in_move() -> bool:
	return is_angel()


func on_floor_in_move(_input: FighterInput) -> bool:
	return is_angel()


## The puff's timer (presentation only reads it).
func after_tick(_input: FighterInput) -> void:
	var angel := is_angel()
	if _was_angel and not angel:
		_poof = POOF_TICKS
	elif _poof > 0:
		_poof -= 1
	_was_angel = angel


func end_step(_match: Match) -> void:
	if _cooldown > 0:
		_cooldown -= 1


# --- Presentation (only reads) ----------------------------------------------------------------


func phase_animation(_move_name: StringName) -> String:
	return String(slot)


## How big the angel is drawn, 0…1: growing in while he transforms, then full.
func angel_size() -> float:
	if not is_angel():
		return 0.0
	if fighter.move == TRANSFORM:
		return clampf((fighter.state_frame + 1) / float(_move().startup), 0.0, 1.0)
	return 1.0


## His own drawing is hidden while he's the angel (draw() draws it).
func strip(_textures: Dictionary) -> Array:
	if not is_angel():
		return []
	if _blank == null:
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		_blank = ImageTexture.create_from_image(image)
	return [_blank, 1, 1, 0]


## Ticks since he started transforming.
func _angel_ticks() -> int:
	return fighter.state_frame + (_move().startup if fighter.move == PHASE else 0)


## The angel flies in front of the platforms' front edges (z 1), which a fighter's feet are
## normally drawn behind; FighterVisuals sets its z_index back at the start of every draw.
func draw_behind(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if is_angel() or _poof > 0:
		visuals.z_index = ANGEL_Z


func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	var center := CENTER * fighter.size_scale()
	if _poof > 0:
		var t := 1.0 - _poof / float(POOF_TICKS)
		visuals.draw_circle(center, 10.0 + 26.0 * t, Color(GLOW, 0.35 * (1.0 - t)))
		visuals.draw_arc(center, 12.0 + 30.0 * t, 0.0, TAU, 32, Color(FLASH, 1.0 - t), 2.0)
	var size := angel_size()
	if size <= 0.0:
		return
	var textures := FighterVisuals.textures_for(fighter.character_id)
	if not textures.has(STRIP):
		return
	var ticks := _angel_ticks()
	if fighter.move == TRANSFORM:
		# A white flash swelling behind it as it appears.
		visuals.draw_circle(center, 44.0 * size, Color(FLASH, 0.5 * (1.0 - size * 0.6)))
	var drawing := ticks / DRAWING_TICKS % DRAWINGS
	var side := FRAME * FighterVisuals.pixel_scale(FRAME) * size * fighter.size_scale()
	visuals.draw_set_transform(center, 0.0, Vector2(fighter.facing, 1))
	visuals.draw_texture_rect_region(textures[STRIP], Rect2(-side / 2.0, -side / 2.0, side, side),
			Rect2(drawing * FRAME, 0, FRAME, FRAME))
	visuals.draw_set_transform(Vector2.ZERO)
