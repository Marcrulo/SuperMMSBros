class_name HaloSelectExtra
extends SelectPoseExtra
## Stig's halo on the character select (docs/specs/characters/stig.md#on-the-character-select):
## while he prays in his signature move, a soft golden light glows behind his head, fading in,
## gently pulsing, and fading out when he stops.

const LIGHT := Color(1.0, 0.9, 0.55)
const CORE := Color(1.0, 0.98, 0.85)

## The middle of his head when praying (game px from the feet, facing right) and the glow's size.
@export var center: Vector2 = Vector2(1, -25)
@export var radius: float = 11.0
## The pose ticks he prays from and to (his folded-hands drawings), and the fade in/out.
@export var pray_from: int = 9
@export var pray_to: int = 74
@export var fade_ticks: int = 10


## How strongly the halo glows (0…1) `pose_tick` ticks into his signature move.
func glow(pose_tick: int) -> float:
	if pose_tick < pray_from or pose_tick > pray_to:
		return 0.0
	var edge := minf(pose_tick - pray_from + 1, pray_to - pose_tick + 1) / float(fade_ticks)
	var pulse := 0.85 + 0.15 * sin(pose_tick * 0.15)
	return minf(edge, 1.0) * pulse


func draw_behind(canvas: CanvasItem, _character_id: String, facing: int, pose_tick: int,
		_animation: String, _drawing: int) -> void:
	var strength := glow(pose_tick)
	if strength <= 0.0:
		return
	var at := Vector2(center.x * facing, center.y)
	# A soft glow: layers getting smaller and brighter toward the middle, and a thin bright ring.
	for k in 6:
		var r := radius * (1.0 - k * 0.12)
		canvas.draw_circle(at, r, Color(LIGHT, 0.14 * strength))
	canvas.draw_arc(at, radius * 0.82, 0.0, TAU, 32, Color(CORE, 0.7 * strength), 1.0)
