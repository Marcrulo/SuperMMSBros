class_name FlashSelectExtra
extends SelectPoseExtra
## Michael's camera flash on the character select (docs/specs/characters/michael.md#on-the-character-select):
## his phone's flash goes off on the flash drawing of his signature move, as in the match (the
## starburst and the cone of light).

## His down special (its startup and hitbox, as in the match).
@export var move: MoveData


## Ticks since the flash went off (1 = the first; 0 = not showing).
func flash_tick(pose_tick: int) -> int:
	var t := pose_tick - move.startup
	return t if t >= 1 and t <= FlashAbility.FLASH_TICKS else 0


func draw(canvas: CanvasItem, _character_id: String, facing: int, pose_tick: int,
		_animation: String, _drawing: int) -> void:
	var t := flash_tick(pose_tick)
	if t > 0:
		FlashAbility.draw_flash(canvas, t, move, facing, 1.0)
