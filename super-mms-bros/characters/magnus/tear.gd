class_name Tear
extends MatchEntity
## One of Magnus's tears (docs/specs/characters/magnus.md#neutral-special--crying-water): flies in
## a falling arc and hits the first other fighter it touches (or is blocked by a shield), then is
## gone; also gone when it falls onto a floor. Added by CryAbility, advanced by the Match one tick
## at a time; drawing only reads.

const DELTA := 1.0 / 60.0
const OUTLINE := Color(0.1, 0.11, 0.17)
const WATER := Color(0.4, 0.68, 1.0)
const SHINE := Color(0.85, 0.95, 1.0)

## Its velocity (px/s).
var velocity: Vector2
## Ticks since it appeared.
var age: int = 0
## The move's values: lifetime, size, damage and knockback.
var data: MoveData
var _gravity: float
## True once it fell onto a floor.
var _landed_on_floor := false
## Called with the victim when its hit lands (not blocked).
var _on_landed: Callable


func setup(owner: int, at: Vector2, start_velocity: Vector2, gravity: float, move_data: MoveData,
		on_landed: Callable) -> void:
	owner_index = owner
	global_position = at
	velocity = start_velocity
	_gravity = gravity
	data = move_data
	_on_landed = on_landed


## Moves by its velocity, then gravity; falling onto a floor (main or pass-through) stops it there.
func advance(match_: Match) -> void:
	var before := global_position
	global_position += velocity * DELTA
	if velocity.y > 0.0:
		var floor_y := match_.get_stage().floor_below(before, true)
		if global_position.y >= floor_y:
			global_position.y = floor_y
			_landed_on_floor = true
	velocity.y += _gravity * DELTA
	age += 1
	queue_redraw()


func is_finished(match_: Match) -> bool:
	return _landed_on_floor or age >= data.projectile_lifetime \
			or not match_.get_stage().blast_zone.has_point(global_position)


func removed_with_owner() -> bool:
	return true


func get_hitbox_rect() -> Rect2:
	return Rect2(global_position - data.hitbox_size / 2.0, data.hitbox_size)


func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	if _landed_on_floor:
		return
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or not victim.can_be_hit():
			continue
		if get_hitbox_rect().intersects(victim.get_hurtbox_rect()):
			hits.append({
				"victim": victim,
				"move": data,
				"side": 1 if velocity.x >= 0.0 else -1,
				"attacker_x": global_position.x,
				"register": func(_victim_index: int) -> void: match_.remove_entity(self),
				"landed": _on_landed,
			})
			return


## A small blue drop, pointed back along its flight, with a light highlight and a dark outline.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, velocity.angle())
	draw_circle(Vector2.ZERO, 3.0, OUTLINE)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(-1, -3), Vector2(-1, 3)]),
		OUTLINE)
	draw_circle(Vector2.ZERO, 2.0, WATER)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(-1, -2), Vector2(-1, 2)]),
		WATER)
	draw_rect(Rect2(0, -1.5, 1, 1), SHINE)
	draw_set_transform(Vector2.ZERO)
	if FighterVisuals.show_boxes:
		var box := get_hitbox_rect()
		box.position -= global_position
		draw_rect(box, FighterVisuals.HITBOX_ACTIVE_COLOR)
