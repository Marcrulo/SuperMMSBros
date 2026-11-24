class_name TorchSelectExtra
extends SelectPoseExtra
## Kim's torch on the character select (docs/specs/characters/kim.md#on-the-character-select): out
## for his signature move (his side special), the tank on the floor behind him, the flame licking
## out for the move's active frames.

## His side special (its startup, active frames and hitbox).
@export var move: MoveData
## How long his signature move lasts (the torch is put away after it).
@export var pose_ticks: int = 58


func torch_out(pose_tick: int) -> bool:
	return pose_tick >= 1 and pose_tick <= pose_ticks


func flame_out(pose_tick: int) -> bool:
	return move.is_active_frame(pose_tick)


func draw(canvas: CanvasItem, _character_id: String, facing: int, pose_tick: int,
		_animation: String, _drawing: int) -> void:
	if not torch_out(pose_tick):
		return
	var flame := TorchAbility.flame_rect(move, facing) if flame_out(pose_tick) else Rect2()
	TorchAbility.draw_torch(canvas, facing, true, flame, pose_tick)
