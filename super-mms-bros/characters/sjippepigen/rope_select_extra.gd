class_name RopeSelectExtra
extends SelectPoseExtra
## Sjippepigen's jump ropes on the character select (docs/specs/characters/sjippepigen.md#on-the-character-select):
## when she locks in they grow out of her hands and spin round her, short, at the match's speed,
## and keep spinning while she stays on the panel.

## The ropes' numbers (count, center, short radius and period, as in the match).
@export var ropes: RopeData
## Ticks the ropes take to grow out to full length.
@export var grow_ticks: int = 12


## How far grown the ropes are (0…1) `pose_tick` ticks into her signature move.
func grown(pose_tick: int) -> float:
	return clampf(float(pose_tick) / grow_ticks, 0.0, 1.0)


## How many turns the ropes have spun, `pose_tick` ticks in (the first tick at 0).
func turns(pose_tick: int) -> float:
	return float(maxi(pose_tick - 1, 0)) / ropes.short_period


func draw(canvas: CanvasItem, character_id: String, facing: int, pose_tick: int,
		animation: String, drawing: int) -> void:
	if pose_tick <= 0:
		return
	var colors := FighterVisuals.rope_colors_for(character_id)
	if colors.is_empty():
		colors = PackedColorArray(RopeAbility.ROPE_COLORS)
	var size := grown(pose_tick)
	for i in ropes.count:
		var ends := RopeAbility.rope_hands(character_id, animation, drawing, i)
		var a := Vector2(ends[0].x * facing, ends[0].y)
		var b := Vector2(ends[1].x * facing, ends[1].y)
		var at := turns(pose_tick) + float(i) / ropes.count
		RopeAbility.draw_rope(canvas, colors[i % colors.size()], a, b,
			func(ahead: float) -> Vector2:
				return RopeAbility.tip_at(ropes, false, at, facing, ahead, size))
