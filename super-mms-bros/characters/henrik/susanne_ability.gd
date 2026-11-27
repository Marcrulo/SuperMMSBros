class_name SusanneAbility
extends FighterAbility
## Henrik's Susanne side special (docs/specs/characters/henrik.md#henrik--guitar): the side special
## (no default projectile) points for its startup, then becomes the phase `susanne_charge` while B is
## held; on the release (or full charge) it becomes `susanne_point` and his secretary Susanne
## (a MatchEntity) appears in front of him, glides forward and throws an uppercut. One at a time.

const CHARGE := &"susanne_charge"
const POINT := &"susanne_point"
## The release drawing (2) shows this many ticks, then the lowering one (3).
const RELEASE_TICKS := 10
## The menace effect behind him while he points (the user's own strip, not in git: drawn only if
## present): its frames are this many ticks each (the GIF's 10 per second), its middle this far
## behind and above his feet (facing right; never mirrored, it's lettering).
const MENACE_FILE := "/menacing.png"
const MENACE_FRAMES := 8
const MENACE_TICKS := 6
const MENACE_AT := Vector2(-26, -30)

## The charge of a release waiting for this tick's spawning, or -1 for none.
var _pending := -1.0
## True while his Susanne is out (as of this tick's spawning).
var _out := false
## The menace strip, loaded on first use (null if it isn't there).
var _menace: Texture2D
var _menace_loaded := false
## The node that draws it in front of everything (made on his first drawing).
var _menace_layer: MenaceLayer


func _numbers() -> SusanneData:
	return data as SusanneData


func phases() -> Array[StringName]:
	return [CHARGE, POINT]


func reset() -> void:
	_pending = -1.0
	_out = false


func replaces(move: StringName) -> bool:
	return move == &"side_special"


## No new point while Susanne is still out.
func pick_special(_input: FighterInput, choice: StringName) -> StringName:
	if choice == &"side_special" and _out:
		return Fighter.NO_MOVE
	return choice


func move_tick(input: FighterInput) -> bool:
	if fighter.move == slot:
		var move_data := fighter.stats.moveset.get(slot) as MoveData
		if fighter.state_frame >= move_data.startup:
			fighter.move = CHARGE
			fighter.state_frame = 0
		else:
			return false
	if fighter.move != CHARGE:
		return false
	var most := _numbers().charge_frames
	if not input.special_held or fighter.state_frame >= most:
		_pending = clampf(float(fighter.state_frame) / most, 0.0, 1.0)
		fighter.move = POINT
		fighter.state_frame = 0
	return true


func spawn_entities(match_: Match) -> void:
	_out = not match_.get_entities(Susanne, fighter.player_index).is_empty()
	if _pending < 0.0:
		return
	var charge := _pending
	_pending = -1.0
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == POINT):
		return  # Hit on the release tick: no Susanne.
	var feet := fighter.global_position
	var her := Susanne.new()
	match_.add_entity(her)
	her.setup(fighter.player_index, fighter.facing,
		feet + Vector2(_numbers().appear_offset * fighter.facing, 0.0),
		feet.x + _numbers().reach(charge) * fighter.facing, charge, _numbers(),
		fighter.character_id)
	_out = true


## His phases have the side special's frames and no hitbox.
func phase_data(_move: StringName) -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phase_finished(move: StringName) -> bool:
	return move == POINT and fighter.state_frame >= _numbers().point_frames


func phase_animation(_move: StringName) -> String:
	return "side_special"


## 0 raising the arm, 1 charging, 2 the release, 3 lowering it.
func drawing(_animation: String, frame: int) -> int:
	if fighter.state != Fighter.State.ATTACK:
		return frame
	match fighter.move:
		slot:
			return 0
		CHARGE:
			return 1
		POINT:
			return 2 if fighter.state_frame < RELEASE_TICKS else 3
	return frame


## The menace effect behind his back from the raised arm to the end of the release — the same
## whatever the charge (no sign of it). Drawn by a MenaceLayer child of his visuals, in front of
## platforms and fighters; this only makes it, on his first drawing.
func draw_behind(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if _menace_layer == null or not is_instance_valid(_menace_layer):
		_menace_layer = MenaceLayer.new(self)
		visuals.add_child.call_deferred(_menace_layer)


## Draws the effect on `canvas` (origin at his feet) while he points; nothing otherwise.
func draw_menace(canvas: CanvasItem) -> void:
	if fighter.state != Fighter.State.ATTACK:
		return
	if not (fighter.move == slot or fighter.move == CHARGE
			or (fighter.move == POINT and fighter.state_frame < RELEASE_TICKS)):
		return
	var texture := _menace_texture()
	if texture == null:
		return
	var width := FighterVisuals.frame_width(texture, MENACE_FRAMES)
	var height := texture.get_height()
	var index := (fighter.state_frame / MENACE_TICKS) % MENACE_FRAMES
	var size := Vector2(width, height) * fighter.size_scale()
	var at := Vector2(MENACE_AT.x * fighter.facing, MENACE_AT.y) * fighter.size_scale()
	canvas.draw_texture_rect_region(texture, Rect2(at - size / 2.0, size),
			Rect2(index * width, 0, width, height))


func _menace_texture() -> Texture2D:
	if not _menace_loaded:
		_menace_loaded = true
		var path := FighterVisuals.SPRITES_DIR + fighter.character_id + MENACE_FILE
		_menace = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _menace


func sounds() -> Dictionary:
	var sound := _numbers().sound
	if sound == null:
		return {}
	return {"start": {CHARGE: &"henrik_point"}, "streams": {&"henrik_point": sound}}
