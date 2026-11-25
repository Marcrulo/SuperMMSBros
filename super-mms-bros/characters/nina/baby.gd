class_name Baby
extends MatchEntity
## Nina's baby (docs/specs/characters/nina.md#up-special--baby-launch): shot out under her by her up
## special, it falls straight down, speeding up, and hits the first other fighter it touches (or is
## blocked by a shield), then is gone. On a floor it lies crying for `cry_ticks`, harmless, and
## fades. Added by BabyAbility, advanced by the Match one tick at a time; drawing only reads.

const DELTA := 1.0 / 60.0
## It fades over its last this many ticks on the floor.
const FADE_TICKS := 12
const OUTLINE := Color(0.1, 0.11, 0.17)
const SKIN := Color(1.0, 0.78, 0.7)
const CHEEK := Color(0.95, 0.55, 0.55)
const HAIR := Color(0.45, 0.28, 0.15)
const BLANKET := Color(0.7, 0.84, 1.0)
const BLANKET_SHADE := Color(0.5, 0.66, 0.9)
const TEAR := Color(0.55, 0.8, 1.0)

## Falling speed (px/s).
var fall_speed: float
## Ticks since it appeared.
var age: int = 0
## True once it landed on a floor (it can't hit any more).
var on_floor := false
## Ticks it has lain on the floor.
var floor_ticks: int = 0
## The move's values: lifetime, size, damage and knockback.
var data: MoveData
var _numbers: BabyData
## Nina's facing when she shot it: the knockback side for a victim right under its center.
var _facing: int = 1


func setup(owner: int, at: Vector2, start_speed: float, numbers: BabyData, move_data: MoveData,
		facing: int) -> void:
	owner_index = owner
	global_position = at
	fall_speed = start_speed
	_numbers = numbers
	data = move_data
	_facing = facing


## Falls by its speed, then gravity; falling onto a floor (main or pass-through) stops it there.
func advance(match_: Match) -> void:
	age += 1
	if on_floor:
		floor_ticks += 1
		queue_redraw()
		return
	var before := global_position
	global_position.y += fall_speed * DELTA
	var floor_y := match_.get_stage().floor_below(before, true)
	if global_position.y >= floor_y:
		global_position.y = floor_y
		on_floor = true
	fall_speed += _numbers.gravity * DELTA
	queue_redraw()


func is_finished(match_: Match) -> bool:
	if on_floor:
		return floor_ticks >= _numbers.cry_ticks
	return age >= data.projectile_lifetime \
			or not match_.get_stage().blast_zone.has_point(global_position)


func removed_with_owner() -> bool:
	return true


func get_hitbox_rect() -> Rect2:
	return Rect2(global_position - data.hitbox_size / 2.0, data.hitbox_size)


func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	if on_floor:
		return
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or not victim.can_be_hit():
			continue
		if get_hitbox_rect().intersects(victim.get_hurtbox_rect()):
			var dx := victim.get_center().x - global_position.x
			hits.append({
				"victim": victim,
				"move": data,
				"side": _facing if dx == 0.0 else (1 if dx > 0.0 else -1),
				"attacker_x": global_position.x,
				"register": func(_victim_index: int) -> void: match_.remove_entity(self),
			})
			return


## A swaddled baby: falling upright with its arms up; on the floor lying on its back, crying, and
## fading out. Positions in game px around its center (on the floor: its bottom on the floor).
func _draw() -> void:
	var fade := 1.0
	if on_floor:
		fade = clampf(float(_numbers.cry_ticks - floor_ticks) / FADE_TICKS, 0.0, 1.0)
	modulate.a = fade
	if on_floor:
		_draw_lying()
	else:
		_draw_falling()
	if FighterVisuals.show_boxes and not on_floor:
		var box := get_hitbox_rect()
		box.position -= global_position
		draw_rect(box, FighterVisuals.HITBOX_ACTIVE_COLOR)


func _draw_falling() -> void:
	# Blanket (body) below, head on top, arms up.
	draw_rect(Rect2(-4, -1, 8, 6), OUTLINE)
	draw_rect(Rect2(-3, 0, 6, 4), BLANKET)
	draw_rect(Rect2(-3, 3, 6, 1), BLANKET_SHADE)
	draw_circle(Vector2(0, -3), 3.5, OUTLINE)
	draw_circle(Vector2(0, -3), 2.6, SKIN)
	draw_rect(Rect2(-1, -6, 2, 1), HAIR)
	draw_rect(Rect2(-2, -3, 1, 1), OUTLINE)  # Closed eyes.
	draw_rect(Rect2(1, -3, 1, 1), OUTLINE)
	draw_rect(Rect2(-5, -4, 2, 2), OUTLINE)  # Arms up.
	draw_rect(Rect2(3, -4, 2, 2), OUTLINE)
	draw_rect(Rect2(-5, -4, 1, 1), SKIN)
	draw_rect(Rect2(4, -4, 1, 1), SKIN)


func _draw_lying() -> void:
	# On its back: head to the left, blanket to the right, its bottom on the floor.
	draw_rect(Rect2(-1, -6, 7, 6), OUTLINE)
	draw_rect(Rect2(0, -5, 5, 4), BLANKET)
	draw_rect(Rect2(0, -2, 5, 1), BLANKET_SHADE)
	draw_circle(Vector2(-3, -3.5), 3.5, OUTLINE)
	draw_circle(Vector2(-3, -3.5), 2.6, SKIN)
	draw_rect(Rect2(-6, -5, 1, 2), HAIR)
	draw_rect(Rect2(-4, -5, 1, 1), OUTLINE)  # Eyes squeezed shut.
	draw_rect(Rect2(-2, -5, 1, 1), OUTLINE)
	draw_rect(Rect2(-3, -3, 1, 2), OUTLINE)  # Mouth open, crying.
	draw_rect(Rect2(-5, -3, 1, 1), CHEEK)
	if (floor_ticks / 6) % 2 == 0:  # Tears blinking.
		draw_rect(Rect2(-5, -4, 1, 1), TEAR)
		draw_rect(Rect2(-1, -4, 1, 1), TEAR)
