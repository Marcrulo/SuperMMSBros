class_name RubberBall
extends MatchEntity
## The green rubber ball of Mette's flask jump (docs/specs/characters/mette.md#mette--potions):
## appears below her feet as she bounces up off it, stays put for a moment and pushes every other
## fighter that touches it away from its center, once each. Added by PotionAbility, advanced by
## the Match one tick at a time; drawing only reads.

var data: PotionData
## Ticks since it appeared.
var age: int = 0
## Player indexes it has pushed.
var _pushed: Array[int] = []


func setup(owner: int, at: Vector2, potion_data: PotionData) -> void:
	owner_index = owner
	global_position = at
	data = potion_data


func advance(_match: Match) -> void:
	age += 1
	queue_redraw()


func is_finished(_match: Match) -> bool:
	return age >= data.ball_frames


func removed_with_owner() -> bool:
	return true


## True if the circle touches `rect`.
func touches(rect: Rect2) -> bool:
	var closest := global_position.clamp(rect.position, rect.end)
	return closest.distance_to(global_position) <= data.ball_radius


## The launch angle above horizontal (degrees) for a fighter centered at `target`: the direction
## from the ball's center `center` to it, mirrored to its side.
static func push_angle(center: Vector2, target: Vector2) -> float:
	var away := target - center
	return rad_to_deg(atan2(-away.y, absf(away.x)))


## Pushes every other fighter touching it (a shield blocks it), once each.
func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or victim.player_index in _pushed \
				or not victim.can_be_hit() or not touches(victim.get_hurtbox_rect()):
			continue
		var push := data.up_ball.duplicate() as MoveData
		push.angle_deg = push_angle(global_position, victim.get_center())
		var dx := victim.get_center().x - global_position.x
		hits.append({
			"victim": victim,
			"move": push,
			"side": 1 if dx >= 0.0 else -1,
			"attacker_x": global_position.x,
			"register": func(victim_index: int) -> void: _pushed.append(victim_index),
		})


func _draw() -> void:
	PotionLook.draw_ball(self, data.ball_radius, age, data.ball_frames)
	if FighterVisuals.show_boxes:
		draw_arc(Vector2.ZERO, data.ball_radius, 0.0, TAU, 24, FighterVisuals.HITBOX_ACTIVE_COLOR)
