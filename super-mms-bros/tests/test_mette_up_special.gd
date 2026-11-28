extends GutTest
## Mette's up special, the flask jump (docs/specs/characters/mette.md#mette--potions). P1 is Mette,
## P2 Casper (default moves). Scripted [idle, up special] starts it on step 2, so frame N of it is
## step N + 1 (frame 5, the throw, is step 6). Main platform top y 192 (x 96…384); nothing above
## x 116.

const MATCH_SCENE := preload("res://match/match.tscn")
const METTE := "slot_10"
const RED := PotionAbility.Potion.RED
const BLUE := PotionAbility.Potion.BLUE
const GREEN := PotionAbility.Potion.GREEN
const AT := Vector2(116, 192)
## Right next to her (inside the blast and the ball).
const NEXT_TO := Vector2(130, 192)
const FAR := Vector2(380, 192)

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = METTE
	Game.p2_character_id = "slot_08"
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	_p1 = _match.get_fighter(0)
	_p2 = _match.get_fighter(1)


func after_each() -> void:
	Game.character_id = _saved_ids[0]
	Game.p2_character_id = _saved_ids[1]


## Mette with `potion` does an up special (holding `move_x`) on step 2; P2 idles at `p2_at`.
func _up_special(potion: PotionAbility.Potion, p2_at := FAR, move_x := 0.0) -> void:
	_p1.spawn_at(AT, 1)
	_p2.spawn_at(p2_at, -1)
	_p1.invulnerable_frames = 0
	_p2.invulnerable_frames = 0
	var special := FighterInput.new()
	special.special_pressed = true
	special.special_held = true
	special.up_held = true
	special.move_x = move_x
	var inputs: Array[FighterInput] = [FighterInput.new(), special]
	for i in 4:
		var hold := FighterInput.new()
		hold.move_x = move_x
		inputs.append(hold)
	_match.set_controller(0, ScriptedController.new(inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)
	_potions().potion = potion


func _steps(count: int) -> void:
	for i in count:
		_match.step()


func _potions() -> PotionAbility:
	return _p1.ability(PotionAbility) as PotionAbility


func _data() -> PotionData:
	return _potions().data as PotionData


func _balls() -> Array[MatchEntity]:
	return _match.get_entities(RubberBall)


## Steps until Mette is HELPLESS (at most `limit`); returns the highest point she reached (min y).
func _rise_until_helpless(limit := 200) -> float:
	var top := _p1.global_position.y
	for i in limit:
		_match.step()
		top = minf(top, _p1.global_position.y)
		if _p1.state == Fighter.State.HELPLESS:
			break
	return top


# --- Data -----------------------------------------------------------------------------------------


func test_flask_jump_numbers() -> void:
	var data := _p1.stats.moveset.ability as PotionData
	assert_eq([data.blast_launch, data.blast_drift, data.blast_area, data.blast_drop],
		[430.0, 60.0, Vector2(44, 28), 10.0])
	var blast := data.up_blast
	assert_eq([blast.startup, blast.active, blast.damage, blast.base_knockback,
			blast.knockback_growth, blast.angle_deg, blast.direction],
		[0, 6, 11.0, 150.0, 1.2, 80.0, MoveData.Direction.AWAY])
	assert_eq([data.bounce_launch, data.bounce_drift, data.ball_radius, data.ball_drop,
			data.ball_frames], [400.0, 80.0, 14.0, 8.0, 24])
	var ball := data.up_ball
	assert_eq([ball.damage, ball.base_knockback, ball.knockback_growth], [3.0, 190.0, 0.9])
	assert_eq([data.float_speed, data.float_frames, data.float_drift], [70.0, 90, 110.0])


# --- Before the throw -----------------------------------------------------------------------------


func test_flask_in_hand_until_the_throw() -> void:
	await _up_special(RED)
	_steps(5)
	assert_eq(_p1.move, &"up_special", "still the startup on frame 4")
	assert_true(_potions().holds_flask())
	_steps(1)
	assert_false(_potions().holds_flask(), "thrown on frame 5")


# --- Red: the blast -------------------------------------------------------------------------------


func test_red_blasts_her_up_on_frame_five() -> void:
	await _up_special(RED)
	_steps(5)
	assert_eq(_p1.velocity.y, 0.0, "nothing before frame 5")
	_steps(1)
	assert_eq(_p1.move, &"mette_blast")
	assert_lt(_p1.velocity.y, -400.0)
	assert_eq(_balls().size(), 0)


func test_red_blast_hits_who_stands_next_to_her_not_her() -> void:
	await _up_special(RED, NEXT_TO)
	_steps(8)
	assert_eq(_p2.percent, 11.0)
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_lt(_p2.velocity.y, 0.0, "launched upward")
	assert_gt(_p2.velocity.x, 0.0, "away from her")
	assert_eq(_p1.percent, 0.0)


func test_red_blast_stays_where_it_went_off() -> void:
	await _up_special(RED)
	_steps(6)
	var blast := _p1.get_hitbox_rect()
	assert_eq(blast, Rect2(AT + Vector2(-22, 10 - 28), Vector2(44, 28)))
	_steps(4)
	assert_eq(_p1.get_hitbox_rect(), blast, "doesn't follow her up")
	_steps(4)
	assert_false(_p1.is_hitbox_active(), "gone after 6 ticks")


func test_red_rises_highest_then_helpless() -> void:
	await _up_special(RED)
	var top := _rise_until_helpless()
	assert_eq(_p1.state, Fighter.State.HELPLESS)
	assert_lt(top, AT.y - 140.0, "430 px/s up against 600 px/s² gravity")


# --- Green: the bounce ----------------------------------------------------------------------------


func test_green_ball_appears_below_her_and_bounces_her() -> void:
	await _up_special(GREEN)
	_steps(6)
	assert_eq(_p1.move, &"mette_bounce")
	assert_lt(_p1.velocity.y, -380.0)
	assert_eq(_balls().size(), 1)
	var ball := _balls()[0] as RubberBall
	assert_eq(ball.global_position, AT + Vector2(0, 8))
	assert_eq(_potions().potion, GREEN, "she keeps her potion")


func test_green_ball_lasts_24_ticks() -> void:
	await _up_special(GREEN)
	_steps(6)
	_steps(23)
	assert_eq(_balls().size(), 1)
	_steps(2)
	assert_eq(_balls().size(), 0)


func test_green_ball_pushes_others_away_from_its_center_once() -> void:
	await _up_special(GREEN, NEXT_TO)
	_steps(7)
	assert_eq(_p2.percent, 3.0)
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_gt(_p2.velocity.x, 0.0, "to the right of the ball: pushed right")
	assert_lt(_p2.velocity.y, 0.0, "its center is above the ball's: pushed up")
	_steps(20)
	assert_eq(_p2.percent, 3.0, "once")
	assert_eq(_p1.percent, 0.0, "never her")


func test_push_angle_is_the_direction_from_the_ball() -> void:
	var c := Vector2(100, 100)
	assert_almost_eq(RubberBall.push_angle(c, Vector2(130, 100)), 0.0, 0.01)
	assert_almost_eq(RubberBall.push_angle(c, Vector2(70, 100)), 0.0, 0.01, "mirrored by side")
	assert_almost_eq(RubberBall.push_angle(c, Vector2(100, 60)), 90.0, 0.01)
	assert_almost_eq(RubberBall.push_angle(c, Vector2(120, 80)), 45.0, 0.01)
	assert_almost_eq(RubberBall.push_angle(c, Vector2(120, 120)), -45.0, 0.01)


func test_green_rises_then_helpless() -> void:
	await _up_special(GREEN)
	var top := _rise_until_helpless()
	assert_eq(_p1.state, Fighter.State.HELPLESS)
	assert_lt(top, AT.y - 120.0)


# --- Blue: the float ------------------------------------------------------------------------------


func test_blue_floats_slowly_for_90_ticks_then_helpless() -> void:
	await _up_special(BLUE, NEXT_TO)
	_steps(6)
	assert_eq(_p1.move, &"mette_float")
	assert_almost_eq(_p1.velocity.y, -70.0, 0.01)
	var start_y := _p1.global_position.y
	_steps(80)
	assert_eq(_p1.move, &"mette_float")
	assert_almost_eq(_p1.velocity.y, -70.0, 0.01, "steady")
	_steps(15)
	assert_eq(_p1.state, Fighter.State.HELPLESS)
	assert_almost_eq(start_y - _p1.global_position.y, 70.0 * 90.0 / 60.0, 6.0)
	assert_eq(_p2.percent, 0.0, "no hit")


func test_blue_float_steers_wider() -> void:
	await _up_special(BLUE, FAR, 1.0)
	_steps(6)
	assert_almost_eq(_p1.velocity.x, 110.0, 0.01)


# --- All three ------------------------------------------------------------------------------------


func test_no_puddle_and_she_keeps_her_potion() -> void:
	for potion: PotionAbility.Potion in [RED, GREEN, BLUE]:
		await _up_special(potion)
		_steps(60)
		assert_eq(_match.get_entities(Puddle).size(), 0, "no puddle")
		assert_eq(_match.get_entities(Flask).size(), 0, "no flask flying")
		assert_eq(_potions().potion, potion)


func test_only_once_per_stay_in_the_air() -> void:
	await _up_special(RED)
	_rise_until_helpless()
	assert_false(_p1.up_special_available)
