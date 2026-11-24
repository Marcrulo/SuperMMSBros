class_name FlaskSelectExtra
extends SelectPoseExtra
## Mette's flask on the character select (docs/specs/characters/mette.md#on-the-character-select):
## a red potion in her hand, as in the match; in her signature move (her neutral special) she
## smashes it after the startup (the burst of glass and potion in front of her), then holds a new
## one once the move is over.

## Her neutral special (its startup).
@export var move: MoveData
## How long her signature move lasts.
@export var pose_ticks: int = 46


func holds_flask(pose_tick: int) -> bool:
	return pose_tick <= move.startup or pose_tick > pose_ticks


## Ticks since the smash while its burst shows (0: not showing).
func burst_tick(pose_tick: int) -> int:
	var since := pose_tick - move.startup
	return since if since > 0 and since <= PotionAbility.BURST_TICKS else 0


func draw(canvas: CanvasItem, character_id: String, facing: int, pose_tick: int,
		animation: String, drawing: int) -> void:
	var f := float(facing)
	var potion := PotionAbility.Potion.RED
	var since := burst_tick(pose_tick)
	if since > 0:
		canvas.draw_set_transform(Vector2(PotionAbility.BURST.x * f, PotionAbility.BURST.y), 0.0,
			Vector2(f, 1.0))
		PotionLook.draw_burst(canvas, potion, since, PotionAbility.BURST_TICKS)
		canvas.draw_set_transform(Vector2.ZERO)
	if not holds_flask(pose_tick):
		return
	var hand := PotionAbility.front_hand(character_id, animation, drawing) + PotionAbility.FLASK_GRIP
	canvas.draw_set_transform(Vector2(hand.x * f, hand.y), 0.0, Vector2(f, 1.0))
	PotionLook.draw_flask(canvas, potion)
	canvas.draw_set_transform(Vector2.ZERO)
