class_name HolyFire
extends MatchEntity
## Stig's orb of holy light (docs/specs/characters/stig.md#side-special--holy-fire): flies
## ahead while he prays and holds K, steered up/down, then explodes — when K is let go (after
## min_ticks), at max_ticks, or on touching another fighter — stronger the longer it flew. If his
## prayer ends first it fizzles out. Added by HolyFireAbility, advanced by the Match one tick at a
## time; drawing only reads.

const DELTA := 1.0 / 60.0
const WHITE := Color8(255, 255, 236)
const PALE := Color8(255, 238, 150)
## A soft pale gold, for the glow.
const LIGHT := Color8(255, 226, 140)

## Set by its ability each tick he prays: K still held, and steering (−1 up, 0, 1 down).
var hold: bool = true
var steer: int = 0
## Its velocity (px/s).
var velocity: Vector2
## Ticks of flight.
var age: int = 0
## True once it went off; ticks since then.
var exploded: bool = false
var explode_age: int = 0
## True if it went out without exploding (his prayer ended).
var fizzled: bool = false
## The explosion's hit (set when it explodes).
var hit: MoveData = null

var _ability: HolyFireAbility
var _numbers: HolyFireData
## Player indexes the explosion already hit.
var _hit_ids: Dictionary[int, bool] = {}


func setup(owner: int, ability: HolyFireAbility, at: Vector2, flying: Vector2) -> void:
	owner_index = owner
	_ability = ability
	_numbers = ability.data as HolyFireData
	global_position = at
	velocity = flying


func advance(_match: Match) -> void:
	queue_redraw()
	if exploded:
		explode_age += 1
		return
	if not _ability.is_casting():
		fizzled = true
		return
	age += 1
	velocity.y = move_toward(velocity.y, steer * _numbers.steer_speed,
			_numbers.steer_accel * DELTA)
	global_position += velocity * DELTA
	if (age >= _numbers.min_ticks and not hold) or age >= _numbers.max_ticks:
		_explode()


## Touching another fighter sets it off.
func interact(match_: Match) -> void:
	if exploded or fizzled:
		return
	var ball := Rect2(global_position - _numbers.ball_size / 2.0, _numbers.ball_size)
	for other in match_.get_fighters():
		if other.player_index == owner_index or not other.can_be_hit():
			continue
		if ball.intersects(other.get_hurtbox_rect()):
			_explode()
			return


func _explode() -> void:
	exploded = true
	explode_age = 0
	hit = _ability.explosion_hit(age)


func is_finished(match_: Match) -> bool:
	if fizzled:
		return true
	if exploded:
		return explode_age >= _numbers.explosion_ticks
	return not match_.get_stage().blast_zone.has_point(global_position)


func removed_with_owner() -> bool:
	return true


## The explosion's hitbox (world).
func explosion_rect() -> Rect2:
	var size := _numbers.weak.hitbox_size
	return Rect2(global_position - size / 2.0, size)


## The explosion hits each other fighter in it once, away from its middle.
func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	if not exploded or explode_age >= _numbers.explosion_ticks:
		return
	var box := explosion_rect()
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or not victim.can_be_hit() \
				or _hit_ids.has(victim.player_index):
			continue
		if not box.intersects(victim.get_hurtbox_rect()):
			continue
		var dx := victim.get_center().x - global_position.x
		hits.append({
			"victim": victim,
			"move": hit,
			"side": (1 if velocity.x >= 0.0 else -1) if is_zero_approx(dx) else int(signf(dx)),
			"attacker_x": global_position.x,
			"register": func(index: int) -> void: _hit_ids[index] = true,
		})


# --- Drawing (only reads) ---------------------------------------------------------------------


func _draw() -> void:
	if exploded:
		_draw_explosion()
	elif not fizzled:
		_draw_ball()
	if FighterVisuals.show_boxes:
		var box := explosion_rect() if exploded \
				else Rect2(global_position - _numbers.ball_size / 2.0, _numbers.ball_size)
		box.position -= global_position
		draw_rect(box, FighterVisuals.HITBOX_ACTIVE_COLOR)


## An orb of light: a white core in soft layered pale-gold glow that gently pulses, a slowly
## turning four-point glint, motes of light circling it and a short trail of fading light dots.
func _draw_ball() -> void:
	var grow := minf(age / 4.0 + 0.4, 1.0)
	var pulse := 1.0 + 0.08 * sin(age * 0.4)
	var back := -velocity.normalized() if velocity != Vector2.ZERO else Vector2.LEFT
	var speed := velocity.length() * DELTA
	# The trail: where it was a few ticks ago, smaller and fainter.
	for i in range(4, 0, -1):
		var at := back * speed * i * 1.6
		var fade := 1.0 - i / 5.0
		draw_circle(at, (4.0 - i * 0.6) * grow, Color(PALE, 0.22 * fade))
		draw_circle(at, (2.0 - i * 0.3) * grow, Color(WHITE, 0.5 * fade))
	# The glow, in soft layers.
	for layer in 4:
		var r := (13.0 - layer * 2.5) * grow * pulse
		draw_circle(Vector2.ZERO, r, Color(LIGHT, 0.10 + layer * 0.06))
	draw_circle(Vector2.ZERO, 5.5 * grow * pulse, Color(PALE, 0.75))
	# The glint: two thin crossed beams, turning slowly.
	var spin := age * 0.05
	for k in 2:
		var dir := Vector2.from_angle(spin + k * PI / 2.0)
		var length := (12.0 + 2.0 * sin(age * 0.3 + k)) * grow
		draw_colored_polygon(PackedVector2Array([dir * length, dir.orthogonal() * 1.2 * grow,
				-dir * length, -dir.orthogonal() * 1.2 * grow]), Color(WHITE, 0.7))
	draw_circle(Vector2.ZERO, 3.5 * grow, WHITE)
	# Motes of light circling it.
	for i in 4:
		var a := age * 0.18 + TAU * i / 4.0
		var at := Vector2(cos(a), sin(a) * 0.6) * (10.0 + 1.5 * sin(age * 0.5 + i)) * grow
		draw_rect(Rect2(at - Vector2(0.5, 0.5), Vector2(1, 1)), Color(WHITE, 0.9))


## A white flash, then a burst of light: rays, an expanding ring and scattered motes, growing to
## the explosion's size and fading.
func _draw_explosion() -> void:
	var t := clampf(explode_age / float(maxi(_numbers.explosion_ticks + 4, 1)), 0.0, 1.0)
	var r := _numbers.weak.hitbox_size.x / 2.0 * (0.45 + 0.55 * sqrt(t))
	var fade := 1.0 - t
	if explode_age < 2:
		draw_circle(Vector2.ZERO, r * 1.2, Color(WHITE, 0.9))
	draw_circle(Vector2.ZERO, r, Color(LIGHT, 0.22 * fade))
	draw_circle(Vector2.ZERO, r * 0.7, Color(PALE, 0.3 * fade))
	# Light rays, long and short, as thin wedges.
	for i in 12:
		var dir := Vector2.from_angle(TAU * i / 12.0 + 0.2)
		var length := (r + 8.0) * (1.0 if i % 2 == 0 else 0.7)
		draw_colored_polygon(PackedVector2Array([dir.orthogonal() * 1.5, dir * length,
				-dir.orthogonal() * 1.5]), Color(WHITE, 0.75 * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(WHITE, 0.9 * fade), 1.5)
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 40, Color(PALE, 0.6 * fade), 1.0)
	# Motes flung outward.
	for i in 8:
		var dir := Vector2.from_angle(TAU * i / 8.0 + 0.6)
		var at := dir * r * (0.9 + 0.4 * t)
		draw_rect(Rect2(at - Vector2(0.5, 0.5), Vector2(1, 1)), Color(WHITE, fade))
	draw_circle(Vector2.ZERO, r * 0.4 * fade, Color(WHITE, fade))
