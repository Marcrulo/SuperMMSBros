class_name ToolSwingAbility
extends FighterAbility
## Kim's tool normals (docs/specs/characters/kim.md#kim--handyman): the move's hitbox and hit are
## the move's own (default pipeline); this stretches the body's five attack drawings over the move's
## own frames (a slow axe) and draws the tool in his fist, turning with his arm. Presentation only.

const OUTLINE := Color(0.1, 0.11, 0.17)
const WOOD := Color(0.62, 0.4, 0.2)
const STEEL := Color(0.74, 0.77, 0.84)
const STEEL_DARK := Color(0.5, 0.54, 0.62)
const YELLOW := Color(0.95, 0.75, 0.15)
const RED := Color(0.85, 0.15, 0.2)
## The attack drawings of the body: before the strike, the strike, after it.
const PRE_DRAWINGS := 2
const STRIKE_DRAWING := 2
const POST_DRAWINGS := 2


func _numbers() -> ToolSwingData:
	return data as ToolSwingData


func _move_data() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


## True while this ability's move is in progress.
func _swinging() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == slot


## The body's drawing for this tick: the first two over the startup, the strike over the active
## frames, the last two over the recovery (`frame` = the shared timing's).
func drawing(_animation: String, frame: int) -> int:
	if not _swinging():
		return frame
	return drawing_at(fighter.state_frame)


## The attack drawing shown on frame `f` of the move.
func drawing_at(f: int) -> int:
	var move_data := _move_data()
	if f <= move_data.startup:
		return clampi(int(float(f - 1) / maxi(move_data.startup, 1) * PRE_DRAWINGS), 0, PRE_DRAWINGS - 1)
	if f <= move_data.startup + move_data.active:
		return STRIKE_DRAWING
	var after := f - move_data.startup - move_data.active - 1
	return STRIKE_DRAWING + 1 + clampi(int(float(after) / maxi(move_data.recovery, 1) * POST_DRAWINGS),
		0, POST_DRAWINGS - 1)


## Where the tool is and how it points on frame `f`: [angle, pivot], in the fist of that frame's
## drawing.
func pose(f: int) -> Array:
	var tool := _numbers()
	var d := drawing_at(f)
	return [tool.angles[d], tool.hands[d]]


## While his fist is behind him (cocked behind his head), the tool is behind his body and head.
func draw_behind(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if _swinging() and _held_behind():
		_draw_tool(visuals)


func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if _swinging() and not _held_behind():
		_draw_tool(visuals)


func _held_behind() -> bool:
	return (pose(fighter.state_frame)[1] as Vector2).x < 0.0


func _draw_tool(visuals: FighterVisuals) -> void:
	var held := pose(fighter.state_frame)
	var f := float(fighter.facing)
	var at: Vector2 = held[1]
	visuals.draw_set_transform(Vector2(at.x * f, at.y), deg_to_rad(held[0]) * f, Vector2(f, 1.0))
	match _numbers().tool:
		&"hammer":
			_draw_hammer(visuals)
		&"axe":
			_draw_axe(visuals)
		&"screwdriver":
			_draw_screwdriver(visuals)
	visuals.draw_set_transform(Vector2.ZERO)


## Along +x from the hand: a thin wooden handle with a small claw hammer's head at the end.
func _draw_hammer(v: FighterVisuals) -> void:
	v.draw_rect(Rect2(-1, -1.5, 11, 3), OUTLINE)
	v.draw_rect(Rect2(0, -0.5, 9, 1), WOOD)
	v.draw_rect(Rect2(8, -4, 4, 7), OUTLINE)
	v.draw_rect(Rect2(9, -3, 2, 5), STEEL)
	v.draw_rect(Rect2(9, -3, 2, 1), Color.WHITE)


## Along +x from the hand: a long wooden handle with an axe head near its end: a short blunt poll
## on the −y side and the blade on the +y side (the side it chops with), flaring out to a curved,
## bright cutting edge.
func _draw_axe(v: FighterVisuals) -> void:
	v.draw_rect(Rect2(-3, -1.5, 26, 3), OUTLINE)
	v.draw_rect(Rect2(-2, -0.5, 24, 1), WOOD)
	var head := PackedVector2Array([Vector2(16.5, -3.5), Vector2(20.5, -3.5), Vector2(20.5, 1),
		Vector2(23.5, 5.5), Vector2(23.5, 8), Vector2(19, 9), Vector2(14.5, 8), Vector2(14.5, 5.5),
		Vector2(16.5, 1)])
	v.draw_colored_polygon(head, STEEL_DARK)
	var cheek := PackedVector2Array([Vector2(17.5, 1), Vector2(19.5, 1), Vector2(22.5, 5.5),
		Vector2(22.5, 7), Vector2(15.5, 7), Vector2(15.5, 5.5)])
	v.draw_colored_polygon(cheek, STEEL)
	v.draw_polyline(PackedVector2Array([Vector2(15, 7.8), Vector2(19, 8.6), Vector2(23, 7.8)]),
		Color.WHITE, 1.0)
	var outline := head.duplicate()
	outline.append(head[0])
	v.draw_polyline(outline, OUTLINE, 1.0)
	v.draw_rect(Rect2(17.5, -1, 2, 1), WOOD)


## Along +x from the hand: a small yellow handle with a red stripe and a thin steel shaft.
func _draw_screwdriver(v: FighterVisuals) -> void:
	v.draw_rect(Rect2(-1, -2, 7, 4), OUTLINE)
	v.draw_rect(Rect2(0, -1, 5, 2), YELLOW)
	v.draw_rect(Rect2(2, -1, 1, 2), RED)
	v.draw_rect(Rect2(6, -1, 10, 2), OUTLINE)
	v.draw_rect(Rect2(6, -0.5, 9, 1), STEEL)
